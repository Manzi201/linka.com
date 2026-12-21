-- Migration 007 -- configurable Marketplace order methods and product variants

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS order_method TEXT DEFAULT 'both'
  CHECK (order_method IN ('system', 'whatsapp', 'both'));

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS available_sizes TEXT[] DEFAULT '{}';

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS delivery_options TEXT[] DEFAULT '{Delivery,Pickup}';

NOTIFY pgrst, 'reload schema';
