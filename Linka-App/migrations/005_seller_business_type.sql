-- Migration 005 — business_type on profiles + category-based seller restrictions
-- Run this in Supabase SQL Editor

-- 1. Add business_type to profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS business_type TEXT;

-- 2. Back-fill from approved seller_applications
UPDATE public.profiles p
SET business_type = sa.business_type
FROM public.seller_applications sa
WHERE sa.user_id = p.id
  AND sa.status = 'approved'
  AND sa.business_type IS NOT NULL;

-- 3. Trigger: sync when admin approves an application
CREATE OR REPLACE FUNCTION public.sync_business_type_on_approval()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'approved' AND OLD.status <> 'approved' THEN
    UPDATE public.profiles
    SET business_type = NEW.business_type
    WHERE id = NEW.user_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_seller_app_approved ON public.seller_applications;
CREATE TRIGGER on_seller_app_approved
  AFTER UPDATE ON public.seller_applications
  FOR EACH ROW EXECUTE FUNCTION public.sync_business_type_on_approval();

-- 4. Trigger: cache business_type when seller applies
CREATE OR REPLACE FUNCTION public.cache_business_type_on_apply()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.profiles
  SET business_type = NEW.business_type
  WHERE id = NEW.user_id
    AND (business_type IS NULL OR role <> 'seller');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_seller_app_insert ON public.seller_applications;
CREATE TRIGGER on_seller_app_insert
  AFTER INSERT ON public.seller_applications
  FOR EACH ROW EXECUTE FUNCTION public.cache_business_type_on_apply();

-- 5. Also update profiles.business_type when seller re-applies with a new type
CREATE OR REPLACE FUNCTION public.update_business_type_on_reapply()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.business_type IS DISTINCT FROM OLD.business_type THEN
    UPDATE public.profiles
    SET business_type = NEW.business_type
    WHERE id = NEW.user_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_seller_app_updated ON public.seller_applications;
CREATE TRIGGER on_seller_app_updated
  AFTER UPDATE OF business_type ON public.seller_applications
  FOR EACH ROW EXECUTE FUNCTION public.update_business_type_on_reapply();

NOTIFY pgrst, 'reload schema';
