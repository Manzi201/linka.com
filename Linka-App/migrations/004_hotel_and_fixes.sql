-- ═══════════════════════════════════════════════════════════════
-- Migration 004 — Hotel Management + seller_applications fix
-- Run this in Supabase SQL Editor
-- ═══════════════════════════════════════════════════════════════

-- ── Fix: ensure all seller_applications columns exist ───────────
-- (guards against partial migration state)
ALTER TABLE public.seller_applications
  ADD COLUMN IF NOT EXISTS description TEXT,
  ADD COLUMN IF NOT EXISTS business_name TEXT,
  ADD COLUMN IF NOT EXISTS business_type TEXT,
  ADD COLUMN IF NOT EXISTS phone TEXT,
  ADD COLUMN IF NOT EXISTS location TEXT,
  ADD COLUMN IF NOT EXISTS admin_note TEXT,
  ADD COLUMN IF NOT EXISTS start_option TEXT DEFAULT 'trial',
  ADD COLUMN IF NOT EXISTS trial_ends_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS subscription_status TEXT DEFAULT 'inactive';

-- Allow update (upsert re-submit)
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'seller_applications' AND policyname = 'Users can update own application'
  ) THEN
    CREATE POLICY "Users can update own application" ON public.seller_applications
      FOR UPDATE TO authenticated USING (auth.uid() = user_id);
  END IF;
END $$;

-- ── Extend services table for Hotel Management ──────────────────
ALTER TABLE public.services
  ADD COLUMN IF NOT EXISTS latitude  DECIMAL,
  ADD COLUMN IF NOT EXISTS longitude DECIMAL,
  ADD COLUMN IF NOT EXISTS room_type TEXT,          -- e.g. Single, Double, Suite, Deluxe
  ADD COLUMN IF NOT EXISTS price_unit TEXT DEFAULT 'service'; -- 'per_night' for hotels

-- ── Hotel bookings table ────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.hotel_bookings (
  id           UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  service_id   UUID REFERENCES public.services(id) ON DELETE CASCADE NOT NULL,
  seller_id    UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  buyer_id     UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  buyer_name   TEXT NOT NULL,
  buyer_phone  TEXT NOT NULL,
  check_in     DATE NOT NULL,
  check_out    DATE NOT NULL,
  nights       INTEGER GENERATED ALWAYS AS (check_out - check_in) STORED,
  total_price  DECIMAL,
  status       TEXT DEFAULT 'pending' CHECK (status IN ('pending','confirmed','cancelled')),
  notes        TEXT,
  created_at   TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_hotel_bookings_service  ON public.hotel_bookings(service_id);
CREATE INDEX IF NOT EXISTS idx_hotel_bookings_seller   ON public.hotel_bookings(seller_id);
CREATE INDEX IF NOT EXISTS idx_hotel_bookings_buyer    ON public.hotel_bookings(buyer_id);

ALTER TABLE public.hotel_bookings ENABLE ROW LEVEL SECURITY;

-- Sellers can see bookings for their services
CREATE POLICY "Sellers see own bookings" ON public.hotel_bookings FOR SELECT
  USING (auth.uid() = seller_id);

-- Buyers can see their own bookings
CREATE POLICY "Buyers see own bookings" ON public.hotel_bookings FOR SELECT
  USING (auth.uid() = buyer_id);

-- Anyone (including unauthenticated) can submit a booking request
CREATE POLICY "Anyone can submit booking" ON public.hotel_bookings FOR INSERT
  WITH CHECK (true);

-- Sellers can update status of bookings for their services
CREATE POLICY "Sellers update booking status" ON public.hotel_bookings FOR UPDATE TO authenticated
  USING (auth.uid() = seller_id);

-- Admins see all
CREATE POLICY "Admins manage all bookings" ON public.hotel_bookings FOR ALL
  USING (EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin'));
