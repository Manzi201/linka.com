-- Add subscription fields to seller_applications
ALTER TABLE public.seller_applications 
  ADD COLUMN IF NOT EXISTS start_option TEXT DEFAULT 'trial' CHECK (start_option IN ('trial','paid')),
  ADD COLUMN IF NOT EXISTS trial_ends_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS subscription_status TEXT DEFAULT 'inactive' CHECK (subscription_status IN ('inactive','trial','active','expired','suspended'));

-- Add subscription fields to profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS seller_trial_ends_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS seller_subscription_status TEXT DEFAULT 'inactive',
  ADD COLUMN IF NOT EXISTS seller_is_active BOOLEAN DEFAULT FALSE;

-- Admin settings table (for seller fees and payment info)
CREATE TABLE IF NOT EXISTS public.admin_settings (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  key TEXT UNIQUE NOT NULL,
  value TEXT,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
INSERT INTO public.admin_settings (key, value) VALUES
  ('seller_setup_fee', '10000'),
  ('seller_monthly_fee', '5000'),
  ('seller_trial_days', '15'),
  ('payment_method', 'MTN MoMo / Airtel Money'),
  ('payment_account', '078XXXXXXX'),
  ('payment_name', 'Linka App Ltd')
ON CONFLICT (key) DO NOTHING;

ALTER TABLE public.admin_settings ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone can read settings" ON public.admin_settings FOR SELECT USING (true);
CREATE POLICY "Only admins can change settings" ON public.admin_settings FOR ALL
  USING (EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin'));

-- When admin approves seller with trial: set trial_ends_at = NOW() + 15 days
-- When admin approves seller with paid: set subscription to active
-- Function to approve seller application
CREATE OR REPLACE FUNCTION approve_seller_application(app_id UUID)
RETURNS void AS $$
DECLARE
  app RECORD;
  trial_days INTEGER;
BEGIN
  SELECT * INTO app FROM public.seller_applications WHERE id = app_id;
  SELECT CAST(value AS INTEGER) INTO trial_days FROM public.admin_settings WHERE key = 'seller_trial_days';
  trial_days := COALESCE(trial_days, 15);

  UPDATE public.seller_applications SET status = 'approved',
    trial_ends_at = CASE WHEN app.start_option = 'trial' THEN NOW() + (trial_days || ' days')::INTERVAL ELSE NULL END,
    subscription_status = CASE WHEN app.start_option = 'trial' THEN 'trial' ELSE 'active' END
  WHERE id = app_id;

  UPDATE public.profiles SET
    role = 'seller',
    seller_is_active = TRUE,
    seller_subscription_status = CASE WHEN app.start_option = 'trial' THEN 'trial' ELSE 'active' END,
    seller_trial_ends_at = CASE WHEN app.start_option = 'trial' THEN NOW() + (trial_days || ' days')::INTERVAL ELSE NULL END
  WHERE id = app.user_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
