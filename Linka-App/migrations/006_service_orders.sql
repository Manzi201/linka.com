-- Service requests placed directly on Linka (not via WhatsApp).
CREATE TABLE IF NOT EXISTS public.service_orders (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  service_id UUID REFERENCES public.services(id) ON DELETE CASCADE NOT NULL,
  seller_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  buyer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  buyer_name TEXT NOT NULL,
  buyer_phone TEXT NOT NULL,
  notes TEXT,
  service_price DECIMAL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending','confirmed','completed','cancelled')),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_service_orders_seller ON public.service_orders(seller_id);
CREATE INDEX IF NOT EXISTS idx_service_orders_buyer ON public.service_orders(buyer_id);

ALTER TABLE public.service_orders ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Service order participants can view" ON public.service_orders;
CREATE POLICY "Service order participants can view" ON public.service_orders
  FOR SELECT TO authenticated USING (auth.uid() = seller_id OR auth.uid() = buyer_id);

DROP POLICY IF EXISTS "Buyers can submit service orders" ON public.service_orders;
CREATE POLICY "Buyers can submit service orders" ON public.service_orders
  FOR INSERT TO authenticated WITH CHECK (
    auth.uid() = buyer_id AND EXISTS (
      SELECT 1 FROM public.services
      WHERE services.id = service_orders.service_id
        AND services.seller_id = service_orders.seller_id
    )
  );

DROP POLICY IF EXISTS "Sellers can update service order status" ON public.service_orders;
CREATE POLICY "Sellers can update service order status" ON public.service_orders
  FOR UPDATE TO authenticated USING (auth.uid() = seller_id)
  WITH CHECK (auth.uid() = seller_id);