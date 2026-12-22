-- Require an approved seller to have a listing in their business category
-- before they can create posts. Admins may always create posts.

CREATE OR REPLACE FUNCTION public.can_create_post()
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
  v_role TEXT;
  v_business_type TEXT;
  v_user_id UUID := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RETURN FALSE;
  END IF;

  SELECT p.role, p.business_type
  INTO v_role, v_business_type
  FROM public.profiles p
  WHERE p.id = v_user_id;

  IF v_role = 'admin' THEN
    RETURN TRUE;
  END IF;

  IF v_role IS DISTINCT FROM 'seller' THEN
    RETURN FALSE;
  END IF;

  v_business_type := COALESCE(NULLIF(BTRIM(v_business_type), ''), 'Other');

  CASE v_business_type
    WHEN 'Fashion & Clothing' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.products
        WHERE seller_id = v_user_id
          AND category IN ('Fashion', 'Men Fashion', 'Women Fashion', 'Kids Fashion', 'Shoes', 'Bags & Accessories', 'Jewelry & Watches')
      ) OR EXISTS (
        SELECT 1 FROM public.services
        WHERE seller_id = v_user_id AND category = 'Tailoring'
      );
    WHEN 'Electronics' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.products
        WHERE seller_id = v_user_id
          AND category IN ('Electronics', 'Phones & Tablets', 'Computers & Laptops', 'TV & Audio', 'Cameras', 'Gaming')
      ) OR EXISTS (
        SELECT 1 FROM public.services
        WHERE seller_id = v_user_id AND category IN ('IT & Tech', 'Electrical')
      );
    WHEN 'Food & Beverages' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.products
        WHERE seller_id = v_user_id AND category IN ('Food', 'Groceries', 'Beverages')
      ) OR EXISTS (
        SELECT 1 FROM public.services
        WHERE seller_id = v_user_id AND category = 'Other'
      );
    WHEN 'Beauty & Health' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.products
        WHERE seller_id = v_user_id AND category IN ('Beauty', 'Health & Wellness', 'Perfumes')
      ) OR EXISTS (
        SELECT 1 FROM public.services
        WHERE seller_id = v_user_id AND category = 'Beauty'
      );
    WHEN 'Home & Living' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.products
        WHERE seller_id = v_user_id
          AND category IN ('Home & Garden', 'Furniture', 'Kitchen & Dining', 'Bedding & Bath', 'Home Decor', 'Appliances')
      ) OR EXISTS (
        SELECT 1 FROM public.services
        WHERE seller_id = v_user_id AND category IN ('Cleaning', 'Plumbing', 'Electrical')
      );
    WHEN 'Vehicles' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.products
        WHERE seller_id = v_user_id AND category IN ('Vehicles', 'Cars', 'Motorcycles', 'Spare Parts')
      ) OR EXISTS (
        SELECT 1 FROM public.services
        WHERE seller_id = v_user_id AND category = 'Transport'
      );
    WHEN 'Real Estate' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.houses WHERE owner_id = v_user_id
      );
    WHEN 'Services' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.services
        WHERE seller_id = v_user_id
          AND category IN ('Cleaning', 'Plumbing', 'Electrical', 'Tutoring', 'Tailoring', 'Photography', 'Transport', 'Beauty', 'IT & Tech', 'Other')
      );
    WHEN 'Hotel Management' THEN
      RETURN EXISTS (
        SELECT 1 FROM public.services
        WHERE seller_id = v_user_id AND category = 'Hotel Management'
      );
    ELSE
      RETURN EXISTS (
        SELECT 1 FROM public.products
        WHERE seller_id = v_user_id
          AND category IN ('Books & Stationery', 'Toys & Games', 'Baby Products', 'Agriculture', 'Art & Crafts', 'Other')
      ) OR EXISTS (
        SELECT 1 FROM public.services
        WHERE seller_id = v_user_id AND category = 'Other'
      );
  END CASE;
END;
$$;

REVOKE ALL ON FUNCTION public.can_create_post() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.can_create_post() TO authenticated;

DROP POLICY IF EXISTS "Users manage own posts" ON public.posts;
DROP POLICY IF EXISTS "Eligible sellers create posts" ON public.posts;
DROP POLICY IF EXISTS "Users update own posts" ON public.posts;
DROP POLICY IF EXISTS "Users delete own posts" ON public.posts;

CREATE POLICY "Eligible sellers create posts"
  ON public.posts FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = user_id AND public.can_create_post());

CREATE POLICY "Users update own posts"
  ON public.posts FOR UPDATE TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users delete own posts"
  ON public.posts FOR DELETE TO authenticated
  USING (auth.uid() = user_id);

NOTIFY pgrst, 'reload schema';
