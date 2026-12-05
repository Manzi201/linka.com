-- ============================================================
-- Linka Payments Table + Order Payment Status
-- Run this in Supabase → SQL Editor
-- ============================================================

-- 1. Create payments table
CREATE TABLE IF NOT EXISTS public.payments (
  id                       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id                 UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  provider                 TEXT NOT NULL CHECK (provider IN ('MTN', 'AIRTEL')),
  phone                    TEXT NOT NULL,
  amount                   NUMERIC(12, 2) NOT NULL,
  currency                 TEXT NOT NULL DEFAULT 'RWF',
  status                   TEXT NOT NULL DEFAULT 'pending'
                             CHECK (status IN ('pending', 'successful', 'failed', 'cancelled')),
  external_reference       TEXT,          -- MTN referenceId / Airtel transactionId
  financial_transaction_id TEXT,          -- Final bank transaction ID from provider
  provider_response        TEXT,          -- Raw JSON from provider (for debugging)
  created_at               TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at               TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Add payment columns to orders table
ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS payment_id     UUID REFERENCES public.payments(id),
  ADD COLUMN IF NOT EXISTS payment_status TEXT DEFAULT 'unpaid'
    CHECK (payment_status IN ('unpaid', 'paid', 'failed', 'refunded'));

-- 3. Update order status to 'paid' when payment succeeds (redundant safety)
CREATE OR REPLACE FUNCTION update_order_on_payment()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'successful' AND OLD.status != 'successful' THEN
    UPDATE public.orders
    SET status = 'paid', payment_status = 'paid', payment_id = NEW.id
    WHERE id = NEW.order_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_payment_success ON public.payments;
CREATE TRIGGER on_payment_success
  AFTER UPDATE ON public.payments
  FOR EACH ROW
  EXECUTE FUNCTION update_order_on_payment();

-- 4. Updated_at auto-update
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS payments_updated_at ON public.payments;
CREATE TRIGGER payments_updated_at
  BEFORE UPDATE ON public.payments
  FOR EACH ROW
  EXECUTE FUNCTION set_updated_at();

-- 5. RLS: users can only see their own payments (via orders)
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own payments"
  ON public.payments FOR SELECT
  USING (
    order_id IN (
      SELECT id FROM public.orders WHERE buyer_id = auth.uid()
    )
  );

-- Edge functions use service_role key → bypass RLS (no policy needed for them)

-- 6. Index for fast lookups
CREATE INDEX IF NOT EXISTS payments_order_id_idx ON public.payments (order_id);
CREATE INDEX IF NOT EXISTS payments_status_idx ON public.payments (status);
