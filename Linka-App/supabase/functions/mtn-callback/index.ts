// supabase/functions/mtn-callback/index.ts
// MTN MoMo calls this URL after customer approves/rejects payment
// Set MTN_CALLBACK_URL = https://<project>.supabase.co/functions/v1/mtn-callback

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

serve(async (req) => {
  try {
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_KEY);
    const body = await req.json();

    console.log("MTN Callback received:", JSON.stringify(body));

    // MTN sends: { referenceId, status, financialTransactionId, reason? }
    const { referenceId, status, financialTransactionId } = body;

    if (!referenceId) {
      return new Response("Missing referenceId", { status: 400 });
    }

    const normalizedStatus =
      status === "SUCCESSFUL" ? "successful" : "failed";

    // ── Update payment record ────────────────────────────────────────────────
    const { data: payment } = await supabase
      .from("payments")
      .update({
        status: normalizedStatus,
        provider_response: JSON.stringify(body),
        financial_transaction_id: financialTransactionId ?? null,
        updated_at: new Date().toISOString(),
      })
      .eq("id", referenceId)
      .select("order_id")
      .single();

    // ── If successful, mark order as PAID ───────────────────────────────────
    if (normalizedStatus === "successful" && payment?.order_id) {
      await supabase
        .from("orders")
        .update({ status: "paid", payment_id: referenceId })
        .eq("id", payment.order_id);

      console.log(`Order ${payment.order_id} marked as PAID`);
    }

    return new Response("OK", { status: 200 });
  } catch (err) {
    console.error("MTN callback error:", err);
    return new Response("Error", { status: 500 });
  }
});
