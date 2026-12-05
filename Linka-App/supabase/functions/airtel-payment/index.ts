// supabase/functions/airtel-payment/index.ts
// Airtel Money Rwanda - Collections API
// Docs: https://developers.airtel.africa/documentation

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

// ─── Airtel Config (set in Supabase Dashboard → Edge Functions → Secrets) ─────
const AIRTEL_BASE_URL =
  Deno.env.get("AIRTEL_BASE_URL") ?? "https://openapiuat.airtel.africa";
const AIRTEL_CLIENT_ID = Deno.env.get("AIRTEL_CLIENT_ID") ?? "";
const AIRTEL_CLIENT_SECRET = Deno.env.get("AIRTEL_CLIENT_SECRET") ?? "";
const AIRTEL_ENVIRONMENT = Deno.env.get("AIRTEL_ENVIRONMENT") ?? "sandbox"; // "sandbox" | "production"

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

// ─── Helper: get Airtel access token ──────────────────────────────────────────
async function getAirtelAccessToken(): Promise<string> {
  const response = await fetch(`${AIRTEL_BASE_URL}/auth/oauth2/token`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      client_id: AIRTEL_CLIENT_ID,
      client_secret: AIRTEL_CLIENT_SECRET,
      grant_type: "client_credentials",
    }),
  });

  if (!response.ok) {
    const error = await response.text();
    throw new Error(`Airtel Auth failed: ${error}`);
  }

  const data = await response.json();
  return data.access_token;
}

// ─── Main handler ─────────────────────────────────────────────────────────────
serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);

    const { phone, amount, orderId, currency = "RWF" } = await req.json();

    // ── Validate inputs ──────────────────────────────────────────────────────
    if (!phone || !amount || !orderId) {
      return new Response(
        JSON.stringify({ error: "phone, amount, and orderId are required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Normalize phone: 0722... → 250722...
    const normalizedPhone = phone.startsWith("0")
      ? `250${phone.substring(1)}`
      : phone.replace(/^\+/, "");

    // Validate Airtel Rwanda prefixes (072x, 073x)
    const localPhone = normalizedPhone.startsWith("250")
      ? normalizedPhone.substring(3)
      : normalizedPhone;
    if (!localPhone.startsWith("72") && !localPhone.startsWith("73")) {
      return new Response(
        JSON.stringify({ error: "Invalid Airtel number. Use 072x or 073x" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // ── Get Airtel access token ──────────────────────────────────────────────
    const accessToken = await getAirtelAccessToken();

    // ── Create transaction reference ─────────────────────────────────────────
    const referenceId = crypto.randomUUID();
    const transactionId = `LINKA-${Date.now()}`;

    // ── Insert payment record in DB ──────────────────────────────────────────
    const { error: insertError } = await supabase.from("payments").insert({
      id: referenceId,
      order_id: orderId,
      provider: "AIRTEL",
      phone: normalizedPhone,
      amount: amount,
      currency: currency,
      status: "pending",
      external_reference: transactionId,
    });

    if (insertError) throw new Error(`DB insert failed: ${insertError.message}`);

    // ── Send payment request to Airtel ───────────────────────────────────────
    const requestBody = {
      reference: `Linka Order ${orderId}`,
      subscriber: {
        country: "RW",
        currency: currency,
        msisdn: normalizedPhone,
      },
      transaction: {
        amount: Math.round(amount),
        country: "RW",
        currency: currency,
        id: transactionId,
      },
    };

    const airtelResponse = await fetch(
      `${AIRTEL_BASE_URL}/merchant/v2/payments/`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${accessToken}`,
          "Content-Type": "application/json",
          "X-Country": "RW",
          "X-Currency": currency,
        },
        body: JSON.stringify(requestBody),
      }
    );

    const responseData = await airtelResponse.json();

    if (!airtelResponse.ok || responseData.status?.code !== "200") {
      const errMsg = responseData.status?.message ?? JSON.stringify(responseData);
      await supabase
        .from("payments")
        .update({ status: "failed", provider_response: errMsg })
        .eq("id", referenceId);

      return new Response(
        JSON.stringify({ error: `Airtel request failed: ${errMsg}` }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Update with Airtel's transaction ID
    const airtelTransactionId = responseData.data?.transaction?.id;
    if (airtelTransactionId) {
      await supabase
        .from("payments")
        .update({ external_reference: airtelTransactionId })
        .eq("id", referenceId);
    }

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
    console.error("Airtel payment error:", err);
    return new Response(
      JSON.stringify({ error: err.message }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
