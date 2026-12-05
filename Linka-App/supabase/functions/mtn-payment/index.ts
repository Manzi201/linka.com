// supabase/functions/mtn-payment/index.ts
// MTN Mobile Money (MoMo) RequestToPay - Rwanda
// Docs: https://momodeveloper.mtn.com/docs/services/collection

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

// ─── MTN MoMo Config (set in Supabase Dashboard → Edge Functions → Secrets) ───
const MTN_BASE_URL =
  Deno.env.get("MTN_BASE_URL") ?? "https://sandbox.momodeveloper.mtn.com";
const MTN_COLLECTION_SUBSCRIPTION_KEY =
  Deno.env.get("MTN_COLLECTION_SUBSCRIPTION_KEY") ?? "";
const MTN_API_USER = Deno.env.get("MTN_API_USER") ?? "";
const MTN_API_KEY = Deno.env.get("MTN_API_KEY") ?? "";
const MTN_CALLBACK_URL = Deno.env.get("MTN_CALLBACK_URL") ?? ""; // Your public URL
const MTN_ENVIRONMENT = Deno.env.get("MTN_ENVIRONMENT") ?? "sandbox"; // "sandbox" | "mtnrwanda"

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

// ─── Helper: get MTN access token ─────────────────────────────────────────────
async function getMtnAccessToken(): Promise<string> {
  const credentials = btoa(`${MTN_API_USER}:${MTN_API_KEY}`);
  const response = await fetch(
    `${MTN_BASE_URL}/collection/token/`,
    {
      method: "POST",
      headers: {
        Authorization: `Basic ${credentials}`,
        "Ocp-Apim-Subscription-Key": MTN_COLLECTION_SUBSCRIPTION_KEY,
      },
    }
  );

  if (!response.ok) {
    const error = await response.text();
    throw new Error(`MTN Auth failed: ${error}`);
  }

  const data = await response.json();
  return data.access_token;
}

// ─── Helper: generate UUID ────────────────────────────────────────────────────
function generateUUID(): string {
  return crypto.randomUUID();
}

// ─── Main handler ─────────────────────────────────────────────────────────────
serve(async (req) => {
  // Handle CORS preflight
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);

    const { phone, amount, orderId, currency = "RWF", payerMessage, payeeNote } =
      await req.json();

    // ── Validate inputs ──────────────────────────────────────────────────────
    if (!phone || !amount || !orderId) {
      return new Response(
        JSON.stringify({ error: "phone, amount, and orderId are required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Normalize Rwanda phone: 0788... → 250788...
    const normalizedPhone = phone.startsWith("0")
      ? `250${phone.substring(1)}`
      : phone.replace(/^\+/, "");

    // Validate MTN Rwanda prefixes (078x, 079x)
    const localPhone = normalizedPhone.startsWith("250")
      ? normalizedPhone.substring(3)
      : normalizedPhone;
    if (!localPhone.startsWith("78") && !localPhone.startsWith("79")) {
      return new Response(
        JSON.stringify({ error: "Invalid MTN number. Use 078x or 079x" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // ── Get MTN access token ─────────────────────────────────────────────────
    const accessToken = await getMtnAccessToken();

    // ── Create payment reference UUID ────────────────────────────────────────
    const referenceId = generateUUID();

    // ── Insert payment record in DB (status: pending) ────────────────────────
    const { error: insertError } = await supabase.from("payments").insert({
      id: referenceId,
      order_id: orderId,
      provider: "MTN",
      phone: normalizedPhone,
      amount: amount,
      currency: currency,
      status: "pending",
      external_reference: referenceId,
    });

    if (insertError) throw new Error(`DB insert failed: ${insertError.message}`);

    // ── Send RequestToPay to MTN ─────────────────────────────────────────────
    const requestBody = {
      amount: String(Math.round(amount)),
      currency: currency,
      externalId: orderId,
      payer: {
        partyIdType: "MSISDN",
        partyId: normalizedPhone,
      },
      payerMessage: payerMessage ?? "Linka Payment",
      payeeNote: payeeNote ?? `Order ${orderId}`,
    };

    const mtnResponse = await fetch(
      `${MTN_BASE_URL}/collection/v1_0/requesttopay`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "X-Reference-Id": referenceId,
          "X-Target-Environment": MTN_ENVIRONMENT,
          "X-Callback-Url": MTN_CALLBACK_URL || undefined,
          "Ocp-Apim-Subscription-Key": MTN_COLLECTION_SUBSCRIPTION_KEY,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(requestBody),
      }
    );

    if (!mtnResponse.ok) {
      const errText = await mtnResponse.text();
      // Update DB status to failed
      await supabase
        .from("payments")
        .update({ status: "failed", provider_response: errText })
        .eq("id", referenceId);

      return new Response(
        JSON.stringify({ error: `MTN request failed: ${errText}` }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // MTN returns 202 Accepted — payment is being processed
    return new Response(
      JSON.stringify({
        success: true,
        referenceId,
        status: "pending",
        message: "Payment request sent. Waiting for customer approval on phone.",
      }),
      { status: 202, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err) {
    console.error("MTN payment error:", err);
    return new Response(
      JSON.stringify({ error: err.message }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
