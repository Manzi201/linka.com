-- Let sellers hide received orders without removing the buyer's order history.
ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS seller_deleted_at TIMESTAMPTZ;
