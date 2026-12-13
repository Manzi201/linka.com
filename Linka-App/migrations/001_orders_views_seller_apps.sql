-- ── Orders table ──────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.orders (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
  buyer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  seller_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  quantity INTEGER DEFAULT 1,
  size TEXT,
  delivery_option TEXT DEFAULT 'Delivery',
  delivery_address TEXT,
  buyer_phone TEXT,
  buyer_name TEXT,
  total_price DECIMAL,
  payment_method TEXT DEFAULT 'Cash on Delivery',
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending','confirmed','shipped','delivered','cancelled')),
  note TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Orders visible to buyer and seller" ON public.orders FOR SELECT
  USING (auth.uid() = buyer_id OR auth.uid() = seller_id);
CREATE POLICY "Buyers can place orders" ON public.orders FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = buyer_id);
CREATE POLICY "Sellers can update order status" ON public.orders FOR UPDATE TO authenticated
  USING (auth.uid() = seller_id);

-- ── Product views ──────────────────────────────────────────────────────
-- Add views column to products table
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS views INTEGER DEFAULT 0;

-- Function to safely increment views
CREATE OR REPLACE FUNCTION increment_product_views(product_id UUID)
RETURNS void AS $$
  UPDATE public.products SET views = views + 1 WHERE id = product_id;
$$ LANGUAGE SQL SECURITY DEFINER;

-- ── Seller applications ────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.seller_applications (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE UNIQUE,
  business_name TEXT,
  business_type TEXT,
  phone TEXT,
  location TEXT,
  description TEXT,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
  admin_note TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE public.seller_applications ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Users can view own application" ON public.seller_applications FOR SELECT
  USING (auth.uid() = user_id);
CREATE POLICY "Users can submit application" ON public.seller_applications FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = user_id);
-- Allow admins to manage all applications (via service role or admin check)
CREATE POLICY "Admins manage all applications" ON public.seller_applications FOR ALL
  USING (EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin'));

-- ── Product promotion requests ─────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.promotion_requests (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  product_id UUID REFERENCES public.products(id) ON DELETE CASCADE UNIQUE,
  seller_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
  admin_note TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE public.promotion_requests ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Sellers see own requests" ON public.promotion_requests FOR SELECT
  USING (auth.uid() = seller_id);
CREATE POLICY "Sellers submit requests" ON public.promotion_requests FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = seller_id);
CREATE POLICY "Admins manage requests" ON public.promotion_requests FOR ALL
  USING (EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin'));
