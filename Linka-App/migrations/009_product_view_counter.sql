ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS views INTEGER DEFAULT 0;

CREATE OR REPLACE FUNCTION public.increment_product_views(product_id UUID)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  UPDATE public.products
  SET views = COALESCE(views, 0) + 1
  WHERE id = $1;
$$;

REVOKE ALL ON FUNCTION public.increment_product_views(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.increment_product_views(UUID) TO anon, authenticated;
