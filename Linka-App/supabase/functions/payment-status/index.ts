// supabase/functions/payment-status/index.ts
// Polls payment status from DB + MTN/Airtel APIs
// Flutter app polls this every 5s while waiting for user to approve on phone

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

const MTN_BASE_URL =
  Deno.env.get("MTN_BASE_URL") ?? "https://sandbox.momodeveloper.mtn.com";
const MTN_COLLECTION_SUBSCRIPTION_KEY =
  Deno.env.get("MTN_COLLECTION_SUBSCRIPTION_KEY") ?? "";
const MTN_API_USER = Deno.env.get("MTN_API_USER") ?? "";
const MTN_API_KEY = Deno.env.get("MTN_API_KEY") ?? "";
const MTN_ENVIRONMENT = Deno.env.get("MTN_ENVIRONMENT") ?? "sandbox";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

async function getMtnAccessToken(): Promise<string> {
  const credentials = btoa(`${MTN_API_USER}:${MTN_API_KEY}`);
  const response = await fetch(`${MTN_BASE_URL}/collection/token/`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${credentials}`,
      "Ocp-Apim-Subscription-Key": MTN_COLLECTION_SUBSCRIPTION_KEY,
    },
  });
  const data = await response.json();
  return data.access_token;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);
    const url = new URL(req.url);
    const referenceId = url.searchParams.get("referenceId");

    if (!referenceId) {
      return new Response(
        JSON.stringify({ error: "referenceId is required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // ── Fetch payment from DB ────────────────────────────────────────────────
    const { data: payment, error } = await supabase
      .from("payments")
      .select("*")
      .eq("id", referenceId)
      .single();

    if (error || !payment) {
      return new Response(
        JSON.stringify({ error: "Payment not found" }),
        { status: 404, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // If already resolved, return immediately from DB (no API call)
    if (payment.status === "successful" || payment.status === "failed") {
      return new Response(
        JSON.stringify({
          referenceId,
          status: payment.status,
          provider: payment.provider,
          amount: payment.amount,
          orderId: payment.order_id,
        }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // ── Still pending: check with MTN API ────────────────────────────────────
    if (payment.provider === "MTN") {
      try {
        const accessToken = await getMtnAccessToken();
        const statusResponse = await fetch(
          `${MTN_BASE_URL}/collection/v1_0/requesttopay/${referenceId}`,
          {
            headers: {
              Authorization: `Bearer ${accessToken}`,
              "X-Target-Environment": MTN_ENVIRONMENT,
              "Ocp-Apim-Subscription-Key": MTN_COLLECTION_SUBSCRIPTION_KEY,
            },
          }
        );

        if (statusResponse.ok) {
          const statusData = await statusResponse.json();
          const mtnStatus = statusData.status; // SUCCESSFUL | FAILED | PENDING

          if (mtnStatus === "SUCCESSFUL") {
            // Update DB and order
            await supabase
              .from("payments")
              .update({ status: "successful", provider_response: JSON.stringify(statusData) })
              .eq("id", referenceId);

            await supabase
              .from("orders")
              .update({ status: "paid", payment_id: referenceId })
              .eq("id", payment.order_id);

            return new Response(
              JSON.stringify({ referenceId, status: "successful", orderId: payment.order_id }),
              { headers: { ...corsHeaders, "Content-Type": "application/json" } }
            );
          } else if (mtnStatus === "FAILED") {
            await supabase
              .from("payments")
              .update({ status: "failed", provider_response: JSON.stringify(statusData) })
              .eq("id", referenceId);

            return new Response(
              JSON.stringify({ referenceId, status: "failed", reason: statusData.reason }),
              { headers: { ...corsHeaders, "Content-Type": "application/json" } }
            );
          }
        }
      } catch (e) {
        console.error("MTN status check error:", e);
      }
    }

    // Still pending (Airtel uses callbacks only, no polling endpoint in sandbox)
    return new Response(
      JSON.stringify({ referenceId, status: "pending" }),
      { headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: err.message }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
