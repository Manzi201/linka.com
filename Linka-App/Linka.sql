-- LINKA APP - FULL CONSOLIDATED DATABASE SCHEMA
-- This script sets up the entire Supabase backend: Profiles, Social, Marketplace, Chat, Ads, and Security.

-- 1. PROFILES TABLE (Includes is_featured and referral logic)
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID REFERENCES auth.users ON DELETE CASCADE PRIMARY KEY,
  username TEXT UNIQUE NOT NULL,
  phone TEXT UNIQUE,
  email TEXT UNIQUE NOT NULL,
  full_name TEXT,
  profile_image TEXT,
  profile_gallery TEXT[] DEFAULT '{}',
  gender TEXT,
  bio TEXT,
  location TEXT,
  birthdate DATE,
  referred_by TEXT,
  referral_code TEXT UNIQUE,
  is_featured BOOLEAN DEFAULT FALSE,
  is_verified BOOLEAN DEFAULT FALSE,
  specialization TEXT,
  experience_years INT DEFAULT 0,
  earnings DECIMAL DEFAULT 0,
  followers_count INT DEFAULT 0,
  following_count INT DEFAULT 0,
  push_token TEXT,
  role TEXT DEFAULT 'user' CHECK (role IN ('user', 'seller', 'admin')),
  is_seller_verified BOOLEAN DEFAULT FALSE,
  accent_color TEXT DEFAULT '#6366F1',
  last_seen TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Safe Column Updates for Profiles
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='gender') THEN
    ALTER TABLE public.profiles ADD COLUMN gender TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='full_name') THEN
    ALTER TABLE public.profiles ADD COLUMN full_name TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='bio') THEN
    ALTER TABLE public.profiles ADD COLUMN bio TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='location') THEN
    ALTER TABLE public.profiles ADD COLUMN location TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='is_featured') THEN
    ALTER TABLE public.profiles ADD COLUMN is_featured BOOLEAN DEFAULT FALSE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='is_verified') THEN
    ALTER TABLE public.profiles ADD COLUMN is_verified BOOLEAN DEFAULT FALSE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='specialization') THEN
    ALTER TABLE public.profiles ADD COLUMN specialization TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='experience_years') THEN
    ALTER TABLE public.profiles ADD COLUMN experience_years INT DEFAULT 0;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='referral_code') THEN
    ALTER TABLE public.profiles ADD COLUMN referral_code TEXT UNIQUE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='earnings') THEN
    ALTER TABLE public.profiles ADD COLUMN earnings DECIMAL DEFAULT 0;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='push_token') THEN
    ALTER TABLE public.profiles ADD COLUMN push_token TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='role') THEN
    ALTER TABLE public.profiles ADD COLUMN role TEXT DEFAULT 'user' CHECK (role IN ('user', 'seller', 'admin'));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='is_seller_verified') THEN
    ALTER TABLE public.profiles ADD COLUMN is_seller_verified BOOLEAN DEFAULT FALSE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='accent_color') THEN
    ALTER TABLE public.profiles ADD COLUMN accent_color TEXT DEFAULT '#6366F1';
  END IF;
END $$;

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS profile_gallery TEXT[] DEFAULT '{}';

-- Ensure all existing profiles have a role set
UPDATE public.profiles SET role = 'user' WHERE role IS NULL;

-- Keep the official Linka administrator profile synchronized.
UPDATE public.profiles
SET
  role = 'admin',
  is_verified = TRUE,
  is_featured = TRUE,
  full_name = COALESCE(full_name, 'Linka Admin'),
  bio = COALESCE(bio, 'Official Linka Administrator')
WHERE lower(email) = 'gadmanzi08@gmail.com';

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public profiles are viewable by everyone" ON public.profiles;
CREATE POLICY "Public profiles are viewable by everyone" ON public.profiles FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile" ON public.profiles FOR UPDATE USING (auth.uid() = id);
DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
CREATE POLICY "Users can insert own profile" ON public.profiles FOR INSERT WITH CHECK (auth.uid() = id);

-- Trigger to automatically create a profile when a new user signs up
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (id, username, email, full_name, profile_image, role)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'username', SPLIT_PART(NEW.email, '@', 1) || '_' || SUBSTRING(NEW.id::TEXT, 1, 5)),
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', NEW.raw_user_meta_data->>'username', SPLIT_PART(NEW.email, '@', 1)),
    NEW.raw_user_meta_data->>'profile_image',
    'user'
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Only create the trigger if it doesn't already exist
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 2. PRODUCTS (Marketplace)
CREATE TABLE IF NOT EXISTS public.products (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  seller_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  name TEXT NOT NULL,
  price DECIMAL NOT NULL,
  description TEXT,
  images TEXT[] DEFAULT '{}',
  location TEXT,
  category TEXT,
  subcategory TEXT,
  old_price DECIMAL,
  stock_quantity INTEGER DEFAULT 1,
  is_featured BOOLEAN DEFAULT FALSE,
  seller_phone TEXT,
  payment_method TEXT,
  payment_account TEXT,
  bank_name TEXT,
  is_negotiable BOOLEAN DEFAULT FALSE,
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,
  available_sizes TEXT[] DEFAULT '{}',
  delivery_options TEXT[] DEFAULT '{Delivery, Pickup}',
  order_method TEXT DEFAULT 'both' CHECK (order_method IN ('system', 'whatsapp', 'both')),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Safe Column Updates for Products
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='is_featured') THEN
    ALTER TABLE public.products ADD COLUMN is_featured BOOLEAN DEFAULT FALSE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='seller_phone') THEN
    ALTER TABLE public.products ADD COLUMN seller_phone TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='payment_method') THEN
    ALTER TABLE public.products ADD COLUMN payment_method TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='payment_account') THEN
    ALTER TABLE public.products ADD COLUMN payment_account TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='bank_name') THEN
    ALTER TABLE public.products ADD COLUMN bank_name TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='is_negotiable') THEN
    ALTER TABLE public.products ADD COLUMN is_negotiable BOOLEAN DEFAULT FALSE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='latitude') THEN
    ALTER TABLE public.products ADD COLUMN latitude DOUBLE PRECISION;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='longitude') THEN
    ALTER TABLE public.products ADD COLUMN longitude DOUBLE PRECISION;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='subcategory') THEN
    ALTER TABLE public.products ADD COLUMN subcategory TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='old_price') THEN
    ALTER TABLE public.products ADD COLUMN old_price DECIMAL;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='stock_quantity') THEN
    ALTER TABLE public.products ADD COLUMN stock_quantity INTEGER DEFAULT 1;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='available_sizes') THEN
    ALTER TABLE public.products ADD COLUMN available_sizes TEXT[] DEFAULT '{}';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='delivery_options') THEN
    ALTER TABLE public.products ADD COLUMN delivery_options TEXT[] DEFAULT '{Delivery, Pickup}';
  END IF;
END $$;

-- Indexes for optimized searching in marketplace
CREATE INDEX IF NOT EXISTS idx_products_category ON public.products(category);
CREATE INDEX IF NOT EXISTS idx_products_seller ON public.products(seller_id);
CREATE INDEX IF NOT EXISTS idx_products_featured ON public.products(is_featured) WHERE is_featured = TRUE;

ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Products readable by all" ON public.products;
CREATE POLICY "Products readable by all" ON public.products FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users manage own products" ON public.products;
CREATE POLICY "Users manage own products" ON public.products FOR ALL TO authenticated USING (auth.uid() = seller_id);

-- 2.1 PRODUCT LIKES
CREATE TABLE IF NOT EXISTS public.product_likes (
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  product_id UUID REFERENCES public.products(id) ON DELETE CASCADE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  PRIMARY KEY (user_id, product_id)
);

ALTER TABLE public.product_likes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Product likes readable by all" ON public.product_likes;
CREATE POLICY "Product likes readable by all" ON public.product_likes FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users can toggle product likes" ON public.product_likes;
CREATE POLICY "Users can toggle product likes" ON public.product_likes FOR ALL TO authenticated USING (auth.uid() = user_id);

-- 3. HOUSES (Real Estate)
CREATE TABLE IF NOT EXISTS public.houses (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  owner_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  title TEXT NOT NULL,
  price DECIMAL NOT NULL,
  location TEXT NOT NULL,
  images TEXT[] DEFAULT '{}',
  description TEXT,
  category TEXT,
  is_featured BOOLEAN DEFAULT FALSE,
  seller_phone TEXT,
  payment_method TEXT,
  payment_account TEXT,
  bank_name TEXT,
  is_negotiable BOOLEAN DEFAULT FALSE,
  bedrooms INTEGER,
  bathrooms INTEGER,
  area DECIMAL,
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Safe Column Updates for Houses
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='is_featured') THEN
    ALTER TABLE public.houses ADD COLUMN is_featured BOOLEAN DEFAULT FALSE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='seller_phone') THEN
    ALTER TABLE public.houses ADD COLUMN seller_phone TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='payment_method') THEN
    ALTER TABLE public.houses ADD COLUMN payment_method TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='payment_account') THEN
    ALTER TABLE public.houses ADD COLUMN payment_account TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='bank_name') THEN
    ALTER TABLE public.houses ADD COLUMN bank_name TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='is_negotiable') THEN
    ALTER TABLE public.houses ADD COLUMN is_negotiable BOOLEAN DEFAULT FALSE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='latitude') THEN
    ALTER TABLE public.houses ADD COLUMN latitude DOUBLE PRECISION;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='longitude') THEN
    ALTER TABLE public.houses ADD COLUMN longitude DOUBLE PRECISION;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='bedrooms') THEN
    ALTER TABLE public.houses ADD COLUMN bedrooms INTEGER;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='bathrooms') THEN
    ALTER TABLE public.houses ADD COLUMN bathrooms INTEGER;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='houses' AND column_name='area') THEN
    ALTER TABLE public.houses ADD COLUMN area DECIMAL;
  END IF;
END $$;

-- Indexes for optimized real estate browsing
CREATE INDEX IF NOT EXISTS idx_houses_category ON public.houses(category);
CREATE INDEX IF NOT EXISTS idx_houses_location ON public.houses(location);
CREATE INDEX IF NOT EXISTS idx_houses_owner ON public.houses(owner_id);

ALTER TABLE public.houses ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Houses readable by all" ON public.houses;
CREATE POLICY "Houses readable by all" ON public.houses FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users manage own houses" ON public.houses;
CREATE POLICY "Users manage own houses" ON public.houses FOR ALL TO authenticated USING (auth.uid() = owner_id);

-- 3.1 HOUSE LIKES
CREATE TABLE IF NOT EXISTS public.house_likes (
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  house_id UUID REFERENCES public.houses(id) ON DELETE CASCADE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  PRIMARY KEY (user_id, house_id)
);

ALTER TABLE public.house_likes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "House likes readable by all" ON public.house_likes;
CREATE POLICY "House likes readable by all" ON public.house_likes FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users can toggle house likes" ON public.house_likes;
CREATE POLICY "Users can toggle house likes" ON public.house_likes FOR ALL TO authenticated USING (auth.uid() = user_id);

-- 4. VIDEOS (Social Feed)
CREATE TABLE IF NOT EXISTS public.videos (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  video_url TEXT NOT NULL,
  thumbnail TEXT,
  caption TEXT,
  likes INT DEFAULT 0,
  views INT DEFAULT 0,
  comments INT DEFAULT 0,
  song_name TEXT,
  link TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='videos' AND column_name='song_name') THEN
    ALTER TABLE public.videos ADD COLUMN song_name TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='videos' AND column_name='link') THEN
    ALTER TABLE public.videos ADD COLUMN link TEXT;
  END IF;
END $$;

ALTER TABLE public.videos ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Videos readable by all" ON public.videos;
CREATE POLICY "Videos readable by all" ON public.videos FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users manage own videos" ON public.videos;
CREATE POLICY "Users manage own videos" ON public.videos FOR ALL TO authenticated USING (auth.uid() = user_id);

-- 4.1 VIDEO LIKES
CREATE TABLE IF NOT EXISTS public.video_likes (
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  video_id UUID REFERENCES public.videos(id) ON DELETE CASCADE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  PRIMARY KEY (user_id, video_id)
);

ALTER TABLE public.video_likes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Video likes readable by all" ON public.video_likes;
CREATE POLICY "Video likes readable by all" ON public.video_likes FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users can toggle likes" ON public.video_likes;
CREATE POLICY "Users can toggle likes" ON public.video_likes FOR ALL TO authenticated USING (auth.uid() = user_id);

-- 4.2 VIDEO COMMENTS
CREATE TABLE IF NOT EXISTS public.video_comments (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  video_id UUID REFERENCES public.videos(id) ON DELETE CASCADE,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  comment TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.video_comments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Comments readable by all" ON public.video_comments;
CREATE POLICY "Comments readable by all" ON public.video_comments FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users can comment" ON public.video_comments;
CREATE POLICY "Users can comment" ON public.video_comments FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can delete own comments" ON public.video_comments;
CREATE POLICY "Users can delete own comments" ON public.video_comments FOR DELETE TO authenticated USING (auth.uid() = user_id);

-- 4.3 POSTS (Generic feed: Images, Reels, Videos, Live)
CREATE TABLE IF NOT EXISTS public.posts (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  content TEXT,
  media_urls TEXT[] DEFAULT '{}',
  media_type TEXT NOT NULL CHECK (media_type IN ('image', 'video', 'reel', 'live')),
  is_live BOOLEAN DEFAULT FALSE,
  is_featured BOOLEAN DEFAULT FALSE,
  likes_count INT DEFAULT 0,
  comments_count INT DEFAULT 0,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE public.posts ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Posts readable by all" ON public.posts;
CREATE POLICY "Posts readable by all" ON public.posts FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users manage own posts" ON public.posts;
CREATE POLICY "Users manage own posts" ON public.posts FOR ALL TO authenticated USING (auth.uid() = user_id);

-- 4.4 POST LIKES
CREATE TABLE IF NOT EXISTS public.post_likes (
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  post_id UUID REFERENCES public.posts(id) ON DELETE CASCADE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  PRIMARY KEY (user_id, post_id)
);

ALTER TABLE public.post_likes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Post likes readable by all" ON public.post_likes;
CREATE POLICY "Post likes readable by all" ON public.post_likes FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users toggle post likes" ON public.post_likes;
CREATE POLICY "Users toggle post likes" ON public.post_likes FOR ALL TO authenticated USING (auth.uid() = user_id);

-- 4.5 POST COMMENTS
CREATE TABLE IF NOT EXISTS public.post_comments (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  post_id UUID REFERENCES public.posts(id) ON DELETE CASCADE,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  comment TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE public.post_comments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Post comments readable by all" ON public.post_comments;
CREATE POLICY "Post comments readable by all" ON public.post_comments FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users can comment on posts" ON public.post_comments;
CREATE POLICY "Users can comment on posts" ON public.post_comments FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);

-- 5. MESSAGES (Real-time Chat with Group Support)
CREATE TABLE IF NOT EXISTS public.messages (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  sender_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  receiver_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  group_id UUID, -- References public.groups(id) added later
  conversation_id TEXT NOT NULL,
  text TEXT NOT NULL,
  message TEXT NOT NULL,
  media_url TEXT,
  media_type TEXT,
  file_name TEXT,
  is_seen BOOLEAN DEFAULT FALSE,
  is_edited BOOLEAN DEFAULT FALSE,
  is_deleted BOOLEAN DEFAULT FALSE,
  is_group_message BOOLEAN DEFAULT FALSE,
  reply_to UUID REFERENCES public.messages(id) ON DELETE SET NULL,
  reply_text TEXT,
  timestamp TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- 5.1 CONVERSATIONS (Metadata for Chat Lists)
CREATE TABLE IF NOT EXISTS public.conversations (
  id TEXT PRIMARY KEY, -- uid1_uid2 or group_uuid
  participant_ids UUID[] NOT NULL,
  last_message TEXT,
  last_message_sender_id UUID REFERENCES public.profiles(id),
  last_message_timestamp TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  is_group BOOLEAN DEFAULT FALSE,
  group_id UUID, -- References public.groups(id) added later
  pinned_by UUID[] DEFAULT '{}',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users view own conversations" ON public.conversations;
CREATE POLICY "Users view own conversations" ON public.conversations 
FOR SELECT TO authenticated 
USING (auth.uid() = ANY(participant_ids));

DROP POLICY IF EXISTS "Users update own conversations" ON public.conversations;
CREATE POLICY "Users update own conversations" ON public.conversations 
FOR UPDATE TO authenticated 
USING (auth.uid() = ANY(participant_ids))
WITH CHECK (auth.uid() = ANY(participant_ids));

DROP POLICY IF EXISTS "Users delete own conversations" ON public.conversations;
CREATE POLICY "Users delete own conversations" ON public.conversations 
FOR DELETE TO authenticated 
USING (auth.uid() = ANY(participant_ids));

-- Function to update conversations on new message
CREATE OR REPLACE FUNCTION public.handle_new_message_conversation()
RETURNS TRIGGER AS $$
DECLARE
    p_ids UUID[];
BEGIN
    IF NEW.is_group_message THEN
        SELECT array_agg(user_id) INTO p_ids FROM public.group_members WHERE group_id = NEW.group_id;
    ELSE
        p_ids := ARRAY[NEW.sender_id, NEW.receiver_id];
    END IF;

    INSERT INTO public.conversations (
        id, 
        participant_ids, 
        last_message, 
        last_message_sender_id, 
        last_message_timestamp, 
        is_group, 
        group_id
    )
    VALUES (
        NEW.conversation_id,
        p_ids,
        NEW.message,
        NEW.sender_id,
        NEW.timestamp,
        NEW.is_group_message,
        NEW.group_id
    )
    ON CONFLICT (id) DO UPDATE SET
        last_message = EXCLUDED.last_message,
        last_message_sender_id = EXCLUDED.last_message_sender_id,
        last_message_timestamp = EXCLUDED.last_message_timestamp,
        participant_ids = EXCLUDED.participant_ids;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_message_inserted ON public.messages;
CREATE TRIGGER on_message_inserted
    AFTER INSERT ON public.messages
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_message_conversation();

-- 5.2 GROUP CHATS
CREATE TABLE IF NOT EXISTS public.groups (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  creator_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  name TEXT NOT NULL,
  description TEXT,
  group_image TEXT,
  only_admins_can_message BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE public.groups ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Groups viewable by members" ON public.groups;
CREATE POLICY "Groups viewable by members" ON public.groups FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Users create groups" ON public.groups;
CREATE POLICY "Users create groups" ON public.groups FOR INSERT TO authenticated WITH CHECK (auth.uid() = creator_id);
DROP POLICY IF EXISTS "Creators update groups" ON public.groups;
CREATE POLICY "Creators update groups" ON public.groups FOR UPDATE TO authenticated USING (auth.uid() = creator_id);

CREATE TABLE IF NOT EXISTS public.group_members (
  group_id UUID REFERENCES public.groups(id) ON DELETE CASCADE,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  role TEXT DEFAULT 'member' CHECK (role IN ('admin', 'member')),
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined')),
  is_muted BOOLEAN DEFAULT FALSE,
  is_pinned BOOLEAN DEFAULT FALSE,
  is_favorite BOOLEAN DEFAULT FALSE,
  last_read_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  joined_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()),
  PRIMARY KEY (group_id, user_id)
);

ALTER TABLE public.group_members ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Members viewable by all" ON public.group_members;
CREATE POLICY "Members viewable by all" ON public.group_members FOR SELECT TO authenticated USING (true);
-- "Users can manage members" policy removed to be replaced by more secure ones below in migration U4.




-- Adding group columns (Safe Migration)
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='groups' AND column_name='only_admins_can_message') THEN
    ALTER TABLE public.groups ADD COLUMN only_admins_can_message BOOLEAN DEFAULT FALSE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='group_members' AND column_name='last_read_at') THEN
    ALTER TABLE public.group_members ADD COLUMN last_read_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();
  END IF;
END $$;

-- Better indexing for chat
CREATE INDEX IF NOT EXISTS idx_messages_conversation ON public.messages(conversation_id);
CREATE INDEX IF NOT EXISTS idx_messages_sender ON public.messages(sender_id);
CREATE INDEX IF NOT EXISTS idx_messages_receiver ON public.messages(receiver_id);
CREATE INDEX IF NOT EXISTS idx_group_members_group ON public.group_members(group_id);

-- Adding group_id to messages (Safe Migration)
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='messages' AND column_name='group_id') THEN
    ALTER TABLE public.messages ADD COLUMN group_id UUID REFERENCES public.groups(id) ON DELETE CASCADE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='messages' AND column_name='is_group_message') THEN
    ALTER TABLE public.messages ADD COLUMN is_group_message BOOLEAN DEFAULT FALSE;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='messages' AND column_name='message') THEN
    ALTER TABLE public.messages ADD COLUMN message TEXT NOT NULL DEFAULT '';
  END IF;
END $$;

-- MIGRATION: Populate conversations from existing messages
INSERT INTO public.conversations (
    id, 
    participant_ids, 
    last_message, 
    last_message_sender_id, 
    last_message_timestamp, 
    is_group, 
    group_id
)
SELECT DISTINCT ON (conversation_id)
    conversation_id,
    CASE 
        WHEN is_group_message THEN (SELECT array_agg(user_id) FROM public.group_members WHERE group_id = m.group_id)
        ELSE ARRAY[sender_id, receiver_id]
    END,
    message,
    sender_id,
    timestamp,
    is_group_message,
    group_id
FROM public.messages m
ORDER BY conversation_id, timestamp DESC
ON CONFLICT (id) DO NOTHING;

-- 6. FOLLOWS (Consolidated)
CREATE TABLE IF NOT EXISTS public.follows (
    follower_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    following_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    PRIMARY KEY (follower_id, following_id)
);

ALTER TABLE public.follows ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Follows readable by all" ON public.follows;
CREATE POLICY "Follows readable by all" ON public.follows FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users manage own follows" ON public.follows;
CREATE POLICY "Users manage own follows" ON public.follows FOR ALL TO authenticated USING (auth.uid() = follower_id);

-- 6.1 BLOCKS
CREATE TABLE IF NOT EXISTS public.blocks (
    blocker_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    blocked_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    PRIMARY KEY (blocker_id, blocked_id)
);

ALTER TABLE public.blocks ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can see who they blocked" ON public.blocks;
CREATE POLICY "Users can see who they blocked" ON public.blocks FOR SELECT USING (auth.uid() = blocker_id);
DROP POLICY IF EXISTS "Users can manage blocks" ON public.blocks;
CREATE POLICY "Users can manage blocks" ON public.blocks FOR ALL TO authenticated USING (auth.uid() = blocker_id);

-- 5.2 MESSAGES POLICIES (Delayed until groups and follows are created)
DROP POLICY IF EXISTS "Users view own messages" ON public.messages;
CREATE POLICY "Users view own messages" ON public.messages 
FOR SELECT TO authenticated 
USING (
  auth.uid() = sender_id 
  OR auth.uid() = receiver_id 
  OR (is_group_message = true AND EXISTS (
      SELECT 1 FROM public.group_members 
      WHERE group_id = messages.group_id 
      AND user_id = auth.uid() 
      AND status = 'accepted'
  ))
);

DROP POLICY IF EXISTS "Users send messages" ON public.messages;
CREATE POLICY "Users send messages" ON public.messages 
FOR INSERT TO authenticated 
WITH CHECK (
  auth.uid() = sender_id 
  AND (
    is_group_message = true 
    OR public.is_admin() -- Admin can message anyone
    OR EXISTS (SELECT 1 FROM public.profiles WHERE id = receiver_id AND role = 'admin') -- Anyone can message an Admin
    OR (
      receiver_id IS NOT NULL AND
      EXISTS (
        SELECT 1 FROM public.follows f 
        WHERE f.follower_id = auth.uid() AND f.following_id = receiver_id
      ) AND 
      EXISTS (
        SELECT 1 FROM public.follows f 
        WHERE f.follower_id = receiver_id AND f.following_id = auth.uid()
      )
    )
  )
);

DROP POLICY IF EXISTS "Users update received status" ON public.messages;
CREATE POLICY "Users update received status" ON public.messages FOR UPDATE TO authenticated USING (auth.uid() = receiver_id) WITH CHECK (auth.uid() = receiver_id);

DROP POLICY IF EXISTS "Users delete messages" ON public.messages;
CREATE POLICY "Users delete messages" ON public.messages 
FOR DELETE TO authenticated 
USING (
  auth.uid() = sender_id 
  OR auth.uid() = receiver_id
  OR (
    is_group_message = true 
    AND EXISTS (
      SELECT 1 FROM public.group_members 
      WHERE group_id = messages.group_id 
      AND user_id = auth.uid() 
      AND role = 'admin'
    )
  )
);

-- 7. STORIES
CREATE TABLE IF NOT EXISTS public.stories (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    type TEXT NOT NULL CHECK (type IN ('video', 'audio', 'image', 'text')),
    url TEXT NOT NULL,
    likes_count INT DEFAULT 0,
    expires_at TIMESTAMP WITH TIME ZONE DEFAULT (TIMEZONE('utc'::text, NOW()) + INTERVAL '24 hours'),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Safe Column Updates for Stories
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='stories' AND column_name='expires_at') THEN
    ALTER TABLE public.stories ADD COLUMN expires_at TIMESTAMP WITH TIME ZONE DEFAULT (TIMEZONE('utc'::text, NOW()) + INTERVAL '24 hours');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='stories' AND column_name='likes_count') THEN
    ALTER TABLE public.stories ADD COLUMN likes_count INT DEFAULT 0;
  END IF;
END $$;

ALTER TABLE public.stories ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Stories readable by all" ON public.stories;
CREATE POLICY "Stories readable by all" ON public.stories FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Users manage own stories" ON public.stories;
CREATE POLICY "Users manage own stories" ON public.stories FOR ALL TO authenticated USING (auth.uid() = user_id);

CREATE TABLE IF NOT EXISTS public.story_likes (
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  story_id UUID REFERENCES public.stories(id) ON DELETE CASCADE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  PRIMARY KEY (user_id, story_id)
);

ALTER TABLE public.story_likes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Story likes viewable by all" ON public.story_likes;
CREATE POLICY "Story likes viewable by all" ON public.story_likes FOR SELECT TO authenticated USING (true);
DROP POLICY IF EXISTS "Users manage story likes" ON public.story_likes;
CREATE POLICY "Users manage story likes" ON public.story_likes FOR ALL TO authenticated USING (auth.uid() = user_id);

-- 8. ADS (Restored)
CREATE TABLE IF NOT EXISTS public.ads (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  title TEXT NOT NULL,
  type TEXT NOT NULL, -- 'image' or 'video'
  image_url TEXT, -- can be null if using media_urls primarily
  target_url TEXT,
  media_urls TEXT[] DEFAULT '{}',
  logo_url TEXT,
  typing_text TEXT,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'active', 'rejected', 'expired')),
  frequency_limit INTEGER DEFAULT 10,
  budget DECIMAL NOT NULL,
  start_date TIMESTAMP WITH TIME ZONE NOT NULL,
  end_date TIMESTAMP WITH TIME ZONE NOT NULL,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Safe Column Updates for Ads
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='ads' AND column_name='media_urls') THEN
    ALTER TABLE public.ads ADD COLUMN media_urls TEXT[] DEFAULT '{}';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='ads' AND column_name='logo_url') THEN
    ALTER TABLE public.ads ADD COLUMN logo_url TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='ads' AND column_name='typing_text') THEN
    ALTER TABLE public.ads ADD COLUMN typing_text TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='ads' AND column_name='status') THEN
    ALTER TABLE public.ads ADD COLUMN status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'active', 'rejected', 'expired'));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='ads' AND column_name='frequency_limit') THEN
    ALTER TABLE public.ads ADD COLUMN frequency_limit INTEGER DEFAULT 10;
  END IF;
  -- Make image_url nullable for video support
  ALTER TABLE public.ads ALTER COLUMN image_url DROP NOT NULL;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='ads' AND column_name='admin_notes') THEN
    ALTER TABLE public.ads ADD COLUMN admin_notes TEXT;
  END IF;
END $$;

ALTER TABLE public.ads ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Ads readable by all" ON public.ads;
CREATE POLICY "Ads readable by all" ON public.ads FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users manage own ads" ON public.ads;
CREATE POLICY "Users manage own ads" ON public.ads FOR ALL TO authenticated USING (auth.uid() = user_id);

-- 8.1 SELLER APPLICATIONS
CREATE TABLE IF NOT EXISTS public.seller_applications (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  business_name TEXT NOT NULL,
  business_description TEXT,
  phone TEXT NOT NULL,
  specialization TEXT,
  owner_name TEXT,
  national_id TEXT,
  tin_number TEXT,
  business_email TEXT,
  business_location TEXT,
  business_type TEXT,
  years_experience INTEGER DEFAULT 0,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  admin_notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Ensure only one pending application per user
CREATE UNIQUE INDEX IF NOT EXISTS idx_seller_apps_pending_unique ON public.seller_applications(user_id) WHERE (status = 'pending');

-- Refresh PostgREST cache
NOTIFY pgrst, 'reload schema';

ALTER TABLE public.seller_applications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users browse own applications" ON public.seller_applications;
CREATE POLICY "Users browse own applications" ON public.seller_applications FOR SELECT USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users create applications" ON public.seller_applications;
CREATE POLICY "Users create applications" ON public.seller_applications FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Admins manage all applications" ON public.seller_applications;
CREATE POLICY "Admins manage all applications" ON public.seller_applications FOR ALL USING (
  EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin')
);

-- 8.2 SUBSCRIPTIONS
CREATE TABLE IF NOT EXISTS public.subscriptions (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  plan_type TEXT NOT NULL,
  status TEXT DEFAULT 'active',
  starts_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users view own subscriptions" ON public.subscriptions;
CREATE POLICY "Users view own subscriptions" ON public.subscriptions FOR SELECT USING (auth.uid() = user_id);

-- 9. WITHDRAWALS
CREATE TABLE IF NOT EXISTS public.withdrawals (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    amount DECIMAL NOT NULL,
    method TEXT NOT NULL CHECK (method IN ('momo', 'airtel')),
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'failed')),
    phone TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE public.withdrawals ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users view own withdrawals" ON public.withdrawals;
CREATE POLICY "Users view own withdrawals" ON public.withdrawals FOR SELECT TO authenticated USING (auth.uid() = user_id);

-- 9.1 ANNOUNCEMENTS (Global Broadcasts)
CREATE TABLE IF NOT EXISTS public.announcements (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    message TEXT NOT NULL,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE public.announcements ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Announcements readable by all" ON public.announcements;
CREATE POLICY "Announcements readable by all" ON public.announcements FOR SELECT USING (true);
DROP POLICY IF EXISTS "Admins manage announcements" ON public.announcements;
CREATE POLICY "Admins manage announcements" ON public.announcements FOR ALL USING (public.is_admin());

-- 10. NOTIFICATIONS
CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    actor_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
    type TEXT NOT NULL,
    title TEXT NOT NULL,
    subtitle TEXT NOT NULL,
    reference_id TEXT,
    is_seen BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE public.notifications DROP CONSTRAINT IF EXISTS notifications_type_check;
ALTER TABLE public.notifications ADD CONSTRAINT notifications_type_check CHECK (type IN (
    'follow', 'product_like', 'house_like', 'post_like', 'video_like', 'story_like', 
    'message', 'new_product', 'new_house', 'new_video', 'story_reply', 'video_comment', 
    'post_comment', 'call_missed', 'group_invite', 'ad_trending', 'ad_approved', 
    'ad_rejected', 'reward_approved', 'reward_rejected', 'order_status', 'booking_status',
    'withdrawal_paid', 'withdrawal_failed'
));

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users view own notifications" ON public.notifications;
CREATE POLICY "Users view own notifications" ON public.notifications FOR SELECT TO authenticated USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users update own notifications" ON public.notifications;
CREATE POLICY "Users update own notifications" ON public.notifications FOR UPDATE TO authenticated USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users delete own notifications" ON public.notifications;
CREATE POLICY "Users delete own notifications" ON public.notifications FOR DELETE TO authenticated USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "Users can insert notifications" ON public.notifications;
CREATE POLICY "Users can insert notifications" ON public.notifications FOR INSERT TO authenticated WITH CHECK (auth.uid() = actor_id);

-- 11. CALL LOGS
CREATE TABLE IF NOT EXISTS public.call_logs (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  caller_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  receiver_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  call_type TEXT NOT NULL CHECK (call_type IN ('audio', 'video')),
  status TEXT NOT NULL DEFAULT 'missed' CHECK (status IN ('missed', 'answered', 'declined')),
  duration_seconds INT DEFAULT 0,
  started_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
  ended_at TIMESTAMP WITH TIME ZONE
);

-- Fix for Call Logs Policies
ALTER TABLE public.call_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users view own call logs" ON public.call_logs;
CREATE POLICY "Users view own call logs" ON public.call_logs FOR SELECT TO authenticated USING (auth.uid() = caller_id OR auth.uid() = receiver_id);

DROP POLICY IF EXISTS "Users can insert call logs" ON public.call_logs;
CREATE POLICY "Users can insert call logs" ON public.call_logs FOR INSERT TO authenticated WITH CHECK (auth.uid() = caller_id);

DROP POLICY IF EXISTS "Users can update own call logs" ON public.call_logs;
CREATE POLICY "Users can update own call logs" ON public.call_logs FOR UPDATE TO authenticated USING (auth.uid() = caller_id OR auth.uid() = receiver_id);

DROP POLICY IF EXISTS "Users can delete own call logs" ON public.call_logs;
CREATE POLICY "Users can delete own call logs" ON public.call_logs FOR DELETE TO authenticated USING (auth.uid() = caller_id OR auth.uid() = receiver_id);

-- --- FUNCTIONS & TRIGGERS ---

-- Function: Handle Follow notifications and counts
CREATE OR REPLACE FUNCTION public.handle_follow_change()
RETURNS TRIGGER AS $$
DECLARE
    follower_name TEXT;
BEGIN
    IF (TG_OP = 'INSERT') THEN
        UPDATE public.profiles SET following_count = following_count + 1 WHERE id = NEW.follower_id;
        UPDATE public.profiles SET followers_count = followers_count + 1 WHERE id = NEW.following_id;
        SELECT username INTO follower_name FROM public.profiles WHERE id = NEW.follower_id;
        INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle)
        VALUES (NEW.following_id, NEW.follower_id, 'follow', 'New Follower', COALESCE(follower_name, 'Someone') || ' started following you');
        RETURN NEW;
    ELSIF (TG_OP = 'DELETE') THEN
        UPDATE public.profiles SET following_count = following_count - 1 WHERE id = OLD.follower_id;
        UPDATE public.profiles SET followers_count = followers_count - 1 WHERE id = OLD.following_id;
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function: Notify followers of new content (Consolidated)
CREATE OR REPLACE FUNCTION public.handle_new_content()
RETURNS TRIGGER AS $$
DECLARE
    creator_name TEXT;
    notif_type TEXT;
    notif_title TEXT;
    notif_sub TEXT;
    actor_id UUID;
BEGIN
    IF TG_TABLE_NAME = 'products' THEN
        actor_id := NEW.seller_id;
        notif_type := 'new_product';
        notif_title := 'New Product';
        SELECT username INTO creator_name FROM public.profiles WHERE id = NEW.seller_id;
        notif_sub := COALESCE(creator_name, 'Someone') || ' posted a new product: ' || NEW.name;
    ELSIF TG_TABLE_NAME = 'houses' THEN
        actor_id := NEW.owner_id;
        notif_type := 'new_house';
        notif_title := 'New Property';
        SELECT username INTO creator_name FROM public.profiles WHERE id = NEW.owner_id;
        notif_sub := COALESCE(creator_name, 'Someone') || ' posted a new house: ' || NEW.title;
    ELSIF TG_TABLE_NAME = 'videos' THEN
        actor_id := NEW.user_id;
        notif_type := 'new_video';
        notif_title := 'New Video';
        SELECT username INTO creator_name FROM public.profiles WHERE id = NEW.user_id;
        notif_sub := COALESCE(creator_name, 'Someone') || ' posted a new video!';
    END IF;

    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    SELECT follower_id, actor_id, notif_type, notif_title, notif_sub, NEW.id::TEXT
    FROM public.follows
    WHERE following_id = actor_id;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger Setup
DROP TRIGGER IF EXISTS on_product_created ON public.products;
CREATE TRIGGER on_product_created AFTER INSERT ON public.products FOR EACH ROW EXECUTE PROCEDURE public.handle_new_content();

DROP TRIGGER IF EXISTS on_house_created ON public.houses;
CREATE TRIGGER on_house_created AFTER INSERT ON public.houses FOR EACH ROW EXECUTE PROCEDURE public.handle_new_content();

DROP TRIGGER IF EXISTS on_video_created ON public.videos;
CREATE TRIGGER on_video_created AFTER INSERT ON public.videos FOR EACH ROW EXECUTE PROCEDURE public.handle_new_content();

DROP TRIGGER IF EXISTS on_follow_change ON public.follows;
CREATE TRIGGER on_follow_change AFTER INSERT OR DELETE ON public.follows FOR EACH ROW EXECUTE PROCEDURE public.handle_follow_change();

-- Trigger: Profile creation and Referral Reward (Consolidated)
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    ref_code TEXT;
    base_username TEXT;
    final_username TEXT;
    counter INT := 0;
BEGIN
  -- Generate a unique referral code
  ref_code := SUBSTRING(REPLACE(gen_random_uuid()::TEXT, '-', ''), 1, 8);
  
  -- Determine base username (use raw metadata or email part)
  base_username := COALESCE(NEW.raw_user_meta_data->>'username', SPLIT_PART(NEW.email, '@', 1));
  final_username := base_username;

  -- Ensure username is unique to prevent INSERT failure
  WHILE EXISTS (SELECT 1 FROM public.profiles WHERE username = final_username) LOOP
    counter := counter + 1;
    final_username := base_username || counter::TEXT;
  END LOOP;

  INSERT INTO public.profiles (
    id, 
    username, 
    full_name,
    email, 
    phone, 
    gender, 
    birthdate, 
    referred_by, 
    referral_code, 
    is_featured, 
    is_verified,
    push_token,
    role
  )
  VALUES (
    NEW.id, 
    final_username,
    COALESCE(NEW.raw_user_meta_data->>'full_name', final_username),
    NEW.email,
    NEW.raw_user_meta_data->>'phone',
    NEW.raw_user_meta_data->>'gender',
    NULLIF(NEW.raw_user_meta_data->>'birthdate', '')::DATE,
    NEW.raw_user_meta_data->>'referred_by',
    ref_code,
    CASE WHEN NEW.email = 'gadmanzi08@gmail.com' THEN TRUE ELSE FALSE END,
    CASE WHEN NEW.email = 'gadmanzi08@gmail.com' THEN TRUE ELSE FALSE END,
    NEW.raw_user_meta_data->>'push_token',
    CASE WHEN NEW.email = 'gadmanzi08@gmail.com' THEN 'admin' ELSE 'user' END
  )
  ON CONFLICT (id) DO UPDATE SET
    username = COALESCE(EXCLUDED.username, profiles.username),
    full_name = COALESCE(EXCLUDED.full_name, profiles.full_name),
    phone = COALESCE(EXCLUDED.phone, profiles.phone),
    gender = COALESCE(EXCLUDED.gender, profiles.gender),
    birthdate = COALESCE(EXCLUDED.birthdate, profiles.birthdate),
    push_token = COALESCE(EXCLUDED.push_token, profiles.push_token),
    role = CASE
      WHEN lower(NEW.email) = 'gadmanzi08@gmail.com' THEN 'admin'
      ELSE COALESCE(profiles.role, EXCLUDED.role)
    END,
    is_featured = CASE
      WHEN lower(NEW.email) = 'gadmanzi08@gmail.com' THEN TRUE
      ELSE COALESCE(profiles.is_featured, EXCLUDED.is_featured)
    END,
    is_verified = CASE
      WHEN lower(NEW.email) = 'gadmanzi08@gmail.com' THEN TRUE
      ELSE COALESCE(profiles.is_verified, EXCLUDED.is_verified)
    END;
  
  -- Handle referral reward
  IF NEW.raw_user_meta_data->>'referred_by' IS NOT NULL THEN
    UPDATE public.profiles SET earnings = earnings + 300 
    WHERE referral_code = NEW.raw_user_meta_data->>'referred_by';
  END IF;

  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  -- Ensure that an error in profile creation doesn't block the user from signing up in Auth
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

-- --- STORAGE BUCKETS ---
INSERT INTO storage.buckets (id, name, public) VALUES
  ('profile_images', 'profile_images', true),
  ('posts', 'posts', true),
  ('videos', 'videos', true),
  ('documents', 'documents', true),
  ('chat-files', 'chat-files', true),
  ('ads', 'ads', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "Public Select" ON storage.objects;
CREATE POLICY "Public Select" ON storage.objects FOR SELECT TO public USING (true);
DROP POLICY IF EXISTS "Authenticated Upload" ON storage.objects;
CREATE POLICY "Authenticated Upload" ON storage.objects FOR INSERT TO authenticated WITH CHECK (true);

-- --- REALTIME & UTILS ---
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables 
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'messages'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.messages;
  END IF;
EXCEPTION WHEN OTHERS THEN END $$;

-- Story Likes Helpers
CREATE OR REPLACE FUNCTION increment_story_likes(story_uuid UUID)
RETURNS void AS $$
BEGIN
  UPDATE public.stories SET likes_count = likes_count + 1 WHERE id = story_uuid;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION decrement_story_likes(story_uuid UUID)
RETURNS void AS $$
BEGIN
  UPDATE public.stories SET likes_count = GREATEST(likes_count - 1, 0) WHERE id = story_uuid;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- --- ADMIN ACCOUNT SETUP ---
-- Set/reset the password in Supabase Dashboard; this SQL block is password-free.
UPDATE auth.users
SET email_confirmed_at = COALESCE(email_confirmed_at, NOW())
WHERE email = 'gadmanzi08@gmail.com';

SELECT id, email, email_confirmed_at FROM auth.users WHERE email = 'gadmanzi08@gmail.com';
-- 12. ORDERS (Marketplace)
CREATE TABLE IF NOT EXISTS public.orders (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  buyer_id UUID CONSTRAINT orders_buyer_id_fkey REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  seller_id UUID CONSTRAINT orders_seller_id_fkey REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  product_id UUID REFERENCES public.products(id) ON DELETE CASCADE NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'cancelled', 'completed')),
  buyer_phone TEXT NOT NULL,
  buyer_location_lat DECIMAL,
  buyer_location_lng DECIMAL,
  buyer_address TEXT,
  quantity INTEGER DEFAULT 1,
  selected_image TEXT,
  selected_size TEXT,
  delivery_choice TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Safe Column Updates for Orders
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='orders' AND column_name='quantity') THEN
    ALTER TABLE public.orders ADD COLUMN quantity INTEGER DEFAULT 1;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='orders' AND column_name='selected_image') THEN
    ALTER TABLE public.orders ADD COLUMN selected_image TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='orders' AND column_name='selected_size') THEN
    ALTER TABLE public.orders ADD COLUMN selected_size TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='orders' AND column_name='delivery_choice') THEN
    ALTER TABLE public.orders ADD COLUMN delivery_choice TEXT CHECK (delivery_choice IN ('Delivery', 'Pickup'));
  END IF;
END $$;

ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own orders" ON public.orders;
CREATE POLICY "Users can view own orders" ON public.orders FOR SELECT USING (auth.uid() = buyer_id OR auth.uid() = seller_id);
DROP POLICY IF EXISTS "Buyers can create orders" ON public.orders;
CREATE POLICY "Buyers can create orders" ON public.orders FOR INSERT WITH CHECK (auth.uid() = buyer_id);
DROP POLICY IF EXISTS "Sellers can update orders" ON public.orders;
CREATE POLICY "Sellers can update orders" ON public.orders FOR UPDATE USING (auth.uid() = seller_id);
DROP POLICY IF EXISTS "Buyers can delete own orders" ON public.orders;
DROP POLICY IF EXISTS "Users can delete own orders" ON public.orders;
CREATE POLICY "Users can delete own orders" ON public.orders FOR DELETE TO authenticated USING (auth.uid() = buyer_id OR auth.uid() = seller_id);

-- 13. BOOKINGS (Real Estate)
CREATE TABLE IF NOT EXISTS public.bookings (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID CONSTRAINT bookings_user_id_fkey REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  owner_id UUID CONSTRAINT bookings_owner_id_fkey REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  house_id UUID REFERENCES public.houses(id) ON DELETE CASCADE NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'confirmed', 'cancelled', 'completed')),
  user_phone TEXT NOT NULL,
  user_location_lat DECIMAL,
  user_location_lng DECIMAL,
  user_address TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users can view own bookings" ON public.bookings;
CREATE POLICY "Users can view own bookings" ON public.bookings FOR SELECT USING (auth.uid() = user_id OR auth.uid() = owner_id);
DROP POLICY IF EXISTS "Users can create bookings" ON public.bookings;
CREATE POLICY "Users can create bookings" ON public.bookings FOR INSERT WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "Owners can update bookings" ON public.bookings;
CREATE POLICY "Owners can update bookings" ON public.bookings FOR UPDATE USING (auth.uid() = owner_id);
DROP POLICY IF EXISTS "Users can delete own bookings" ON public.bookings;
CREATE POLICY "Users can delete own bookings" ON public.bookings FOR DELETE TO authenticated USING (auth.uid() = user_id OR auth.uid() = owner_id);

-- Refresh PostgREST cache
NOTIFY pgrst, 'reload schema';

-- Trigger: Notify seller of new order
CREATE OR REPLACE FUNCTION public.handle_new_order()
RETURNS TRIGGER AS $$
DECLARE
    buyer_name TEXT;
BEGIN
    SELECT username INTO buyer_name FROM public.profiles WHERE id = NEW.buyer_id;
    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    VALUES (NEW.seller_id, NEW.buyer_id, 'message', 'New Order', COALESCE(buyer_name, 'Someone') || ' placed a new order.', NEW.id::TEXT);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_order_created ON public.orders;
CREATE TRIGGER on_order_created AFTER INSERT ON public.orders FOR EACH ROW EXECUTE PROCEDURE public.handle_new_order();

-- Trigger: Notify owner of new booking
CREATE OR REPLACE FUNCTION public.handle_new_booking()
RETURNS TRIGGER AS $$
DECLARE
    user_name TEXT;
BEGIN
    SELECT username INTO user_name FROM public.profiles WHERE id = NEW.user_id;
    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    VALUES (NEW.owner_id, NEW.user_id, 'message', 'New Booking', COALESCE(user_name, 'Someone') || ' booked your property.', NEW.id::TEXT);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_booking_created ON public.bookings;
CREATE TRIGGER on_booking_created AFTER INSERT ON public.bookings FOR EACH ROW EXECUTE PROCEDURE public.handle_new_booking();

-- Trigger: Notify buyer of order status update
CREATE OR REPLACE FUNCTION public.handle_order_status_update()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.status <> NEW.status THEN
        INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
        VALUES (NEW.buyer_id, NEW.seller_id, 'message', 'Order Updated', 'Your order status has been updated to: ' || NEW.status, NEW.id::TEXT);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_order_status_updated ON public.orders;
CREATE TRIGGER on_order_status_updated AFTER UPDATE ON public.orders FOR EACH ROW EXECUTE PROCEDURE public.handle_order_status_update();

-- Trigger: Notify user of booking status update
CREATE OR REPLACE FUNCTION public.handle_booking_status_update()
RETURNS TRIGGER AS $$
BEGIN
    IF OLD.status <> NEW.status THEN
        INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
        VALUES (NEW.user_id, NEW.owner_id, 'message', 'Booking Updated', 'Your booking status has been updated to: ' || NEW.status, NEW.id::TEXT);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_booking_status_updated ON public.bookings;
CREATE TRIGGER on_booking_status_updated AFTER UPDATE ON public.bookings FOR EACH ROW EXECUTE PROCEDURE public.handle_booking_status_update();

-- 15. ADMIN SPECIFIC POLICIES (Fixes admin seller approval and other overrides)
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN AS $$
  SELECT EXISTS(
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role = 'admin'
  );
$$ LANGUAGE sql SECURITY DEFINER;

-- Helper to check if a user is an admin of a specific group (Security Definer to avoid RLS recursion)
CREATE OR REPLACE FUNCTION public.is_group_admin(gid UUID)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.group_members
    WHERE group_id = gid
    AND user_id = auth.uid()
    AND role = 'admin'
    AND status = 'accepted'
  );
$$ LANGUAGE sql SECURITY DEFINER;

-- Add admin policy to profiles table
DROP POLICY IF EXISTS "Admins can update all profiles" ON public.profiles;
CREATE POLICY "Admins can update all profiles" ON public.profiles FOR UPDATE USING (public.is_admin());

-- Add admin policy to ads table
DROP POLICY IF EXISTS "Admins can manage all ads" ON public.ads;
CREATE POLICY "Admins can manage all ads" ON public.ads FOR ALL USING (public.is_admin());

-- Add admin policy to seller_applications table
DROP POLICY IF EXISTS "Admins can manage all applications" ON public.seller_applications;
CREATE POLICY "Admins can manage all applications" ON public.seller_applications FOR ALL USING (public.is_admin());

-- Add admin policy to houses table (optional but good for moderation)
DROP POLICY IF EXISTS "Admins can manage all houses" ON public.houses;
CREATE POLICY "Admins can manage all houses" ON public.houses FOR ALL USING (public.is_admin());

-- Add admin policy to products table (optional but good for moderation)
DROP POLICY IF EXISTS "Admins can manage all products" ON public.products;
CREATE POLICY "Admins can manage all products" ON public.products FOR ALL USING (public.is_admin());

-- Add admin policy to orders table
DROP POLICY IF EXISTS "Admins can manage all orders" ON public.orders;
CREATE POLICY "Admins can manage all orders" ON public.orders FOR ALL USING (public.is_admin());

-- Add admin policy to bookings table
DROP POLICY IF EXISTS "Admins can manage all bookings" ON public.bookings;
CREATE POLICY "Admins can manage all bookings" ON public.bookings FOR ALL USING (public.is_admin());

-- --- MESSAGE REPLY FIX ---
-- 1. Kuraho constraint iriho ubu
ALTER TABLE public.messages 
DROP CONSTRAINT IF EXISTS messages_reply_to_fkey;

-- 2. Shyiraho nshya ikubiyemo "ON DELETE SET NULL"
-- Ibi bituma ubutumwa busibwa nubwo bwaba bwasubijwe (replied to)
ALTER TABLE public.messages
ADD CONSTRAINT messages_reply_to_fkey 
FOREIGN KEY (reply_to) 
REFERENCES public.messages(id) 
ON DELETE SET NULL;

-- 16. AD REWARD SYSTEM
CREATE TABLE IF NOT EXISTS public.ad_reward_claims (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  ad_id UUID REFERENCES public.ads(id) ON DELETE CASCADE NOT NULL,
  amount DECIMAL NOT NULL,
  screenshot_url TEXT NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  ip_address TEXT,
  admin_notes TEXT,
  verified_at TIMESTAMP WITH TIME ZONE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL
);

-- Safe Migration for verified_at column
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='ad_reward_claims' AND column_name='verified_at') THEN
    ALTER TABLE public.ad_reward_claims ADD COLUMN verified_at TIMESTAMP WITH TIME ZONE;
  END IF;
END $$;

-- Ensure only one claim per user per ad
CREATE UNIQUE INDEX IF NOT EXISTS idx_ad_reward_claims_user_ad_unique ON public.ad_reward_claims(user_id, ad_id);

-- Index for admin performance
CREATE INDEX IF NOT EXISTS idx_ad_reward_claims_status ON public.ad_reward_claims(status) WHERE status = 'pending';

-- RLS Policies
ALTER TABLE public.ad_reward_claims ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own reward claims" ON public.ad_reward_claims;
CREATE POLICY "Users can view own reward claims" ON public.ad_reward_claims FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can submit reward claims" ON public.ad_reward_claims;
CREATE POLICY "Users can submit reward claims" ON public.ad_reward_claims FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins can manage all reward claims" ON public.ad_reward_claims;
CREATE POLICY "Admins can manage all reward claims" ON public.ad_reward_claims FOR ALL USING (public.is_admin());

-- Refresh PostgREST cache
NOTIFY pgrst, 'reload schema';

-- Update Profile Images
UPDATE public.profiles 
SET profile_image = REPLACE(profile_image, 'https://xspvldealkcmxxmsomil.supabase.co', 'https://linka-cdn.jobopportunitiesd.workers.dev')
WHERE profile_image LIKE '%xspvldealkcmxxmsomil.supabase.co%';

-- Update Group Images
UPDATE public.groups 
SET group_image = REPLACE(group_image, 'https://xspvldealkcmxxmsomil.supabase.co', 'https://linka-cdn.jobopportunitiesd.workers.dev')
WHERE group_image LIKE '%xspvldealkcmxxmsomil.supabase.co%';

-- --- ADMIN ACCOUNT SETUP (FINAL VERSION) ---
-- IMPORTANT: To login as admin, you MUST FIRST create the user in the Supabase Dashboard:
-- 1. Go to Authentication -> Users -> Add User -> Create New User
-- 2. Use Email: gadmanzi08@gmail.com and set a password (check 'Auto-confirm email')
-- 3. Then, RUN this SQL below to make the account a real admin:

-- Ensure role is set to 'admin' in profiles table for the admin account
UPDATE public.profiles 
SET role = 'admin'
WHERE email = 'gadmanzi08@gmail.com';

-- Verify Admin Status (Run after you create the account in Dashboard)
SELECT id, email, role FROM public.profiles WHERE email = 'gadmanzi08@gmail.com';

-- --- RECENT IMAGE UPDATES (LINKA CDN) ---
-- Profiles
UPDATE public.profiles 
SET profile_image = REPLACE(profile_image, 'https://xspvldealkcmxxmsomil.supabase.co', 'https://linka-cdn.jobopportunitiesd.workers.dev')
WHERE profile_image LIKE '%xspvldealkcmxxmsomil.supabase.co%';

-- Groups
UPDATE public.groups 
SET group_image = REPLACE(group_image, 'https://xspvldealkcmxxmsomil.supabase.co', 'https://linka-cdn.jobopportunitiesd.workers.dev')
WHERE group_image LIKE '%xspvldealkcmxxmsomil.supabase.co%';

-- ============================================================
-- LINKA SCHEMA UPDATE — 2026-04-01
-- Incremental migrations for recent app features.
-- Safe to re-run on an existing Supabase project.
-- ============================================================

-- ---------------------------------------------------------------
-- U1. ADS TABLE — ensure all new columns exist
-- ---------------------------------------------------------------
DO $$
BEGIN
  -- external / target URL (already named target_url in schema, keep both aliases safe)
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='ads' AND column_name='target_url') THEN
    ALTER TABLE public.ads ADD COLUMN target_url TEXT;
  END IF;
  -- admin notes column
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='ads' AND column_name='admin_notes') THEN
    ALTER TABLE public.ads ADD COLUMN admin_notes TEXT;
  END IF;
  -- Make image_url nullable (video ads don't need it)
  ALTER TABLE public.ads ALTER COLUMN image_url DROP NOT NULL;
  -- Make start_date / end_date have a default so optional callers don't fail
  ALTER TABLE public.ads ALTER COLUMN start_date SET DEFAULT NOW();
  ALTER TABLE public.ads ALTER COLUMN end_date SET DEFAULT (NOW() + INTERVAL '30 days');
END $$;

-- Indexes for ads
CREATE INDEX IF NOT EXISTS idx_ads_user      ON public.ads(user_id);
CREATE INDEX IF NOT EXISTS idx_ads_status    ON public.ads(status);
CREATE INDEX IF NOT EXISTS idx_ads_is_active ON public.ads(is_active) WHERE is_active = TRUE;

-- Allow authenticated users to INSERT their own ads
DROP POLICY IF EXISTS "Users can insert own ads" ON public.ads;
CREATE POLICY "Users can insert own ads" ON public.ads
  FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = user_id);

-- ---------------------------------------------------------------
-- U2. STORAGE — ads bucket subfolders (banners, videos, logos)
--     All uploads now go to Supabase Storage directly.
-- ---------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public)
  VALUES ('ads', 'ads', true)
  ON CONFLICT (id) DO UPDATE SET public = true;

-- Allow authenticated users to delete their own uploaded files
DROP POLICY IF EXISTS "Authenticated Delete Own" ON storage.objects;
CREATE POLICY "Authenticated Delete Own" ON storage.objects
  FOR DELETE TO authenticated
  USING (auth.uid()::text = (storage.foldername(name))[1]);

-- ---------------------------------------------------------------
-- U3. NOTIFICATIONS — redundant type constraint removed (consolidated at top)
-- ---------------------------------------------------------------

-- Ensure sender can update/edit their own messages (for edit + delete)
DROP POLICY IF EXISTS "Senders can update own messages" ON public.messages;
CREATE POLICY "Senders can update own messages" ON public.messages
  FOR UPDATE TO authenticated
  USING (auth.uid() = sender_id)
  WITH CHECK (auth.uid() = sender_id);

-- ---------------------------------------------------------------
-- U4. GROUP MEMBERS — fix pending invitation RLS & recursion fix
-- ---------------------------------------------------------------
DROP POLICY IF EXISTS "Users update own membership" ON public.group_members;
DROP POLICY IF EXISTS "Group admins manage members" ON public.group_members;
DROP POLICY IF EXISTS "Creator can delete members" ON public.group_members;

-- 1. Users can update their own membership (accepting invites, settings)
DROP POLICY IF EXISTS "Users update own membership" ON public.group_members;
CREATE POLICY "Users update own membership" ON public.group_members
  FOR UPDATE TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- 2. Admins and Creators can manage all members (Recursive check fixed with SECURITY DEFINER function)
DROP POLICY IF EXISTS "Admins and Creators manage members" ON public.group_members;
CREATE POLICY "Admins and Creators manage members" ON public.group_members
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.groups g 
      WHERE g.id = group_members.group_id 
      AND g.creator_id = auth.uid()
    )
    OR public.is_group_admin(group_id)
  );

-- 3. Users can leave a group
DROP POLICY IF EXISTS "Users can leave group" ON public.group_members;
CREATE POLICY "Users can leave group" ON public.group_members
  FOR DELETE TO authenticated
  USING (auth.uid() = user_id);

-- ---------------------------------------------------------------
-- U5. AD REWARD CLAIMS — video-only reward enforcement
--     Add a trigger that rejects reward claims on non-video ads
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.validate_reward_claim_type()
RETURNS TRIGGER AS $$
DECLARE
  ad_type TEXT;
BEGIN
  SELECT type INTO ad_type FROM public.ads WHERE id = NEW.ad_id;
  IF ad_type IS DISTINCT FROM 'video' THEN
    RAISE EXCEPTION 'Reward claims are only allowed for video ads.';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS validate_reward_claim_type_trigger ON public.ad_reward_claims;
CREATE TRIGGER validate_reward_claim_type_trigger
  BEFORE INSERT ON public.ad_reward_claims
  FOR EACH ROW EXECUTE PROCEDURE public.validate_reward_claim_type();

-- ---------------------------------------------------------------
-- U6. AD REWARD CLAIM — admin approval triggers earnings credit
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_reward_claim_approval()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.status = 'pending' AND NEW.status = 'approved' THEN
    -- Send a notification
    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    VALUES (NEW.user_id, NEW.user_id, 'reward_approved', 'Reward Approved',
            'Your ad reward of ' || NEW.amount || ' RWF has been approved!', NEW.id::TEXT);
  ELSIF OLD.status = 'pending' AND NEW.status = 'rejected' THEN
    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    VALUES (NEW.user_id, NEW.user_id, 'reward_rejected', 'Reward Rejected',
            'Your reward claim was reviewed and rejected. ' || COALESCE(NEW.admin_notes, ''), NEW.id::TEXT);
  END IF;
  -- Stamp updated_at
  NEW.updated_at := NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_reward_claim_status_changed ON public.ad_reward_claims;
CREATE TRIGGER on_reward_claim_status_changed
  BEFORE UPDATE ON public.ad_reward_claims
  FOR EACH ROW EXECUTE PROCEDURE public.handle_reward_claim_approval();

-- ---------------------------------------------------------------
-- U7. AD STATUS CHANGE — notify advertiser when ad is approved/rejected
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_ad_status_change()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.status IS DISTINCT FROM NEW.status THEN
    IF NEW.status = 'active' THEN
      INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
      VALUES (NEW.user_id, NEW.user_id, 'ad_approved', 'Ad Approved',
              'Your ad "' || NEW.title || '" is now live!', NEW.id::TEXT);
    ELSIF NEW.status = 'rejected' THEN
      INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
      VALUES (NEW.user_id, NEW.user_id, 'ad_rejected', 'Ad Rejected',
              'Your ad "' || NEW.title || '" was rejected. ' || COALESCE(NEW.admin_notes, ''), NEW.id::TEXT);
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_ad_status_changed ON public.ads;
CREATE TRIGGER on_ad_status_changed
  AFTER UPDATE ON public.ads
  FOR EACH ROW EXECUTE PROCEDURE public.handle_ad_status_change();

-- ---------------------------------------------------------------
-- U8. GROUP INVITE — trigger to notify invited user
-- ---------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_group_invite()
RETURNS TRIGGER AS $$
DECLARE
  grp_name TEXT;
BEGIN
  -- Only fire on new pending membership rows
  IF NEW.status = 'pending' THEN
    SELECT name INTO grp_name FROM public.groups WHERE id = NEW.group_id;
    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    VALUES (NEW.user_id, auth.uid(), 'group_invite', 'Group Invitation',
            'You have been invited to join "' || COALESCE(grp_name, 'a group') || '"',
            NEW.group_id::TEXT);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_group_invite ON public.group_members;
CREATE TRIGGER on_group_invite
  AFTER INSERT ON public.group_members
  FOR EACH ROW EXECUTE PROCEDURE public.handle_group_invite();

-- ---------------------------------------------------------------
-- U9. WITHDRAWALS — allow authenticated users to insert own records
-- ---------------------------------------------------------------
DROP POLICY IF EXISTS "Users can request withdrawals" ON public.withdrawals;
CREATE POLICY "Users can request withdrawals" ON public.withdrawals
  FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins manage withdrawals" ON public.withdrawals;
CREATE POLICY "Admins manage withdrawals" ON public.withdrawals
  FOR ALL USING (public.is_admin());

-- ---------------------------------------------------------------
-- U10. REALTIME — ensure all key tables are in the realtime publication
-- ---------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND tablename='notifications') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
  END IF;
EXCEPTION WHEN OTHERS THEN END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND tablename='group_members') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.group_members;
  END IF;
EXCEPTION WHEN OTHERS THEN END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND tablename='ad_reward_claims') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.ad_reward_claims;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND tablename='conversations') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.conversations;
  END IF;
EXCEPTION WHEN OTHERS THEN END $$;

-- ---------------------------------------------------------------
-- ---------------------------------------------------------------
-- U11. SUBSCRIPTIONS — starts_at & BLOCKS TABLE
-- ---------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='subscriptions' AND column_name='starts_at') THEN
    ALTER TABLE public.subscriptions ADD COLUMN starts_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS public.blocks (
    blocker_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    blocked_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT TIMEZONE('utc'::text, NOW()) NOT NULL,
    PRIMARY KEY (blocker_id, blocked_id)
);

-- U12. ADS — budget defaults
ALTER TABLE public.ads ALTER COLUMN budget SET DEFAULT 5000;

-- U13. SOCIAL — auto-unfollow on block
CREATE OR REPLACE FUNCTION public.handle_unfollow_on_block()
RETURNS TRIGGER AS $$
BEGIN
    DELETE FROM public.follows 
    WHERE (follower_id = NEW.blocker_id AND following_id = NEW.blocked_id)
       OR (follower_id = NEW.blocked_id AND following_id = NEW.blocker_id);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_user_blocked ON public.blocks;
CREATE TRIGGER on_user_blocked
    AFTER INSERT ON public.blocks
    FOR EACH ROW EXECUTE FUNCTION public.handle_unfollow_on_block();

-- FINAL: Reload PostgREST schema cache
NOTIFY pgrst, 'reload schema';

-- MIGRATION: Ensure all existing active users have profiles
-- Run this once if you have existing users missing profiles
DO $$
BEGIN
  INSERT INTO public.profiles (id, username, email, full_name, profile_image, role)
  SELECT 
    id, 
    COALESCE(raw_user_meta_data->>'username', SPLIT_PART(email, '@', 1) || '_' || SUBSTRING(id::TEXT, 1, 5)),
    email,
    COALESCE(raw_user_meta_data->>'full_name', raw_user_meta_data->>'username', SPLIT_PART(email, '@', 1)),
    raw_user_meta_data->>'profile_image',
    'user'
  FROM auth.users
  ON CONFLICT (id) DO NOTHING;
END $$;

-- ---------------------------------------------------------------
-- U14. WITHDRAWALS ENHANCEMENTS — 2026-04-03
-- ---------------------------------------------------------------
DO $$
BEGIN
  -- 1. Add admin_notes if it doesn't exist
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='withdrawals' AND column_name='admin_notes') THEN
    ALTER TABLE public.withdrawals ADD COLUMN admin_notes TEXT;
  END IF;
  
  -- 2. Add processed_at if it doesn't exist
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='withdrawals' AND column_name='processed_at') THEN
    ALTER TABLE public.withdrawals ADD COLUMN processed_at TIMESTAMP WITH TIME ZONE;
  END IF;

  -- 3. Update status constraint to include 'paid' and 'rejected'
  ALTER TABLE public.withdrawals DROP CONSTRAINT IF EXISTS withdrawals_status_check;
  ALTER TABLE public.withdrawals ADD CONSTRAINT withdrawals_status_check 
    CHECK (status IN ('pending', 'completed', 'failed', 'paid', 'rejected'));

  -- 4. Add source column for withdrawals
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='withdrawals' AND column_name='source') THEN
    ALTER TABLE public.withdrawals ADD COLUMN source TEXT DEFAULT 'earnings';
  END IF;

  -- 5. Add claim_ids column for reward withdrawals
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='withdrawals' AND column_name='claim_ids') THEN
    ALTER TABLE public.withdrawals ADD COLUMN claim_ids TEXT[];
  END IF;

  -- 6. Update ad_reward_claims status constraint
  ALTER TABLE public.ad_reward_claims DROP CONSTRAINT IF EXISTS ad_reward_claims_status_check;
  ALTER TABLE public.ad_reward_claims ADD CONSTRAINT ad_reward_claims_status_check 
    CHECK (status IN ('pending', 'approved', 'rejected', 'withdrawn', 'paid'));
END $$;

-- Update notifications check to include withdrawal types
ALTER TABLE public.notifications DROP CONSTRAINT IF EXISTS notifications_type_check;
ALTER TABLE public.notifications ADD CONSTRAINT notifications_type_check CHECK (type IN (
    'follow', 'product_like', 'house_like', 'post_like', 'video_like', 'story_like', 
    'message', 'new_product', 'new_house', 'new_video', 'story_reply', 'video_comment', 
    'post_comment', 'call_missed', 'group_invite', 'ad_trending', 'ad_approved', 
    'ad_rejected', 'reward_approved', 'reward_rejected', 'order_status', 'booking_status',
    'withdrawal_paid', 'withdrawal_failed'
));

-- Function: Handle withdrawal status changes (Refund if failed/rejected)
CREATE OR REPLACE FUNCTION public.handle_withdrawal_status_change()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.status = 'pending' AND (NEW.status = 'failed' OR NEW.status = 'rejected') THEN
    -- 1. Refund earnings based on source
    IF NEW.source = 'rewards' AND NEW.claim_ids IS NOT NULL THEN
      -- Mark associated rewards as 'approved' again instead of crediting money to profile
      UPDATE public.ad_reward_claims 
      SET status = 'approved' 
      WHERE id = ANY(NEW.claim_ids::uuid[]);
    ELSE
      -- Standard earnings refund to profile
      UPDATE public.profiles SET earnings = earnings + NEW.amount WHERE id = NEW.user_id;
    END IF;
    
    -- 2. Notify user of failure
    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    VALUES (NEW.user_id, NEW.user_id, 'withdrawal_failed', 'Withdrawal Failed',
            'Your withdrawal of ' || NEW.amount || ' RWF was ' || NEW.status || '. ' || COALESCE(NEW.admin_notes, ''), NEW.id::TEXT);
            
  ELSIF OLD.status = 'pending' AND (NEW.status = 'completed' OR NEW.status = 'paid') THEN
    -- 1. If reward withdrawal, mark associated claims as 'paid'
    IF NEW.source = 'rewards' AND NEW.claim_ids IS NOT NULL THEN
      UPDATE public.ad_reward_claims 
      SET status = 'paid' 
      WHERE id = ANY(NEW.claim_ids::uuid[]);
    END IF;

    -- 2. Notify user of success
    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    VALUES (NEW.user_id, NEW.user_id, 'withdrawal_paid', 'Withdrawal Paid',
            'Your withdrawal of ' || NEW.amount || ' RWF has been successfully processed!', NEW.id::TEXT);
  END IF;

  -- Stamp processed_at
  IF NEW.status != 'pending' AND OLD.status = 'pending' THEN
    NEW.processed_at := NOW();
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function: Enforce withdrawal limits (1000 minimum for rewards, 2/day)
CREATE OR REPLACE FUNCTION public.validate_withdrawal_request()
RETURNS TRIGGER AS $$
DECLARE
    daily_count INT;
BEGIN
    -- 1. Check minimum 1000 threshold for rewards
    IF NEW.source = 'rewards' AND NEW.amount < 1000 THEN
        RAISE EXCEPTION 'Minimum withdrawal for rewards is 1,000 RWF.';
    END IF;

    -- 2. Check 2 withdrawals per day limit
    SELECT COUNT(*) INTO daily_count 
    FROM public.withdrawals 
    WHERE user_id = NEW.user_id 
      AND created_at >= (NOW() AT TIME ZONE 'UTC')::DATE;

    IF daily_count >= 2 THEN
        RAISE EXCEPTION 'You have reached the daily limit of 2 withdrawals.';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger: On withdrawal request
DROP TRIGGER IF EXISTS on_withdrawal_requested ON public.withdrawals;
CREATE TRIGGER on_withdrawal_requested
    BEFORE INSERT ON public.withdrawals
    FOR EACH ROW EXECUTE FUNCTION public.validate_withdrawal_request();

-- Trigger: On withdrawal status change
DROP TRIGGER IF EXISTS on_withdrawal_status_changed ON public.withdrawals;
CREATE TRIGGER on_withdrawal_status_changed
  BEFORE UPDATE ON public.withdrawals
  FOR EACH ROW EXECUTE PROCEDURE public.handle_withdrawal_status_change();

-- Ensure withdrawals are in realtime
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND tablename='withdrawals') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.withdrawals;
  END IF;
EXCEPTION WHEN OTHERS THEN END $$;

-- FINAL: Reload PostgREST schema cache
NOTIFY pgrst, 'reload schema';


-- ============================================================
-- PAYMENTS TABLE (MTN MoMo + Airtel Money)
-- ============================================================

-- 1. Payments table
CREATE TABLE IF NOT EXISTS public.payments (
  id                       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id                 UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  provider                 TEXT NOT NULL CHECK (provider IN ('MTN', 'AIRTEL')),
  phone                    TEXT NOT NULL,
  amount                   NUMERIC(12, 2) NOT NULL,
  currency                 TEXT NOT NULL DEFAULT 'RWF',
  status                   TEXT NOT NULL DEFAULT 'pending'
                             CHECK (status IN ('pending', 'successful', 'failed', 'cancelled')),
  external_reference       TEXT,
  financial_transaction_id TEXT,
  provider_response        TEXT,
  created_at               TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at               TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Add payment columns to orders table
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='orders' AND column_name='payment_id') THEN
    ALTER TABLE public.orders ADD COLUMN payment_id UUID REFERENCES public.payments(id);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='orders' AND column_name='payment_status') THEN
    ALTER TABLE public.orders ADD COLUMN payment_status TEXT DEFAULT 'unpaid'
      CHECK (payment_status IN ('unpaid', 'paid', 'failed', 'refunded'));
  END IF;
END $$;

-- 3. Trigger: auto-update order to PAID when payment succeeds
CREATE OR REPLACE FUNCTION public.update_order_on_payment()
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
  EXECUTE FUNCTION public.update_order_on_payment();

-- 4. Trigger: auto set updated_at on payments
CREATE OR REPLACE FUNCTION public.set_payments_updated_at()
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
  EXECUTE FUNCTION public.set_payments_updated_at();

-- 5. RLS: users can only view their own payments (via orders)
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own payments" ON public.payments;
CREATE POLICY "Users can view own payments"
  ON public.payments FOR SELECT
  USING (
    order_id IN (
      SELECT id FROM public.orders WHERE buyer_id = auth.uid()
    )
  );

-- 6. Indexes
CREATE INDEX IF NOT EXISTS payments_order_id_idx ON public.payments (order_id);
CREATE INDEX IF NOT EXISTS payments_status_idx ON public.payments (status);
CREATE INDEX IF NOT EXISTS payments_provider_idx ON public.payments (provider);

-- 7. Realtime for payments (so Flutter can listen to status changes)
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND tablename='payments') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.payments;
  END IF;
EXCEPTION WHEN OTHERS THEN END $$;

-- RELOAD
NOTIFY pgrst, 'reload schema';


-- ════════════════════════════════════════════════════════════
-- WEB UPDATE — Marketplace stock, post likes, orders
-- Run this in Supabase SQL Editor to sync with the web app
-- ════════════════════════════════════════════════════════════

-- 1. Ensure products.stock_quantity exists and defaults to 1
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='products' AND column_name='stock_quantity') THEN
    ALTER TABLE public.products ADD COLUMN stock_quantity INTEGER DEFAULT 1;
  END IF;
END $$;
-- Make sure existing products with NULL stock show as available
UPDATE public.products SET stock_quantity = 1 WHERE stock_quantity IS NULL;

-- 2. Post likes table (replaces the likes column approach)
CREATE TABLE IF NOT EXISTS public.post_likes (
  post_id UUID REFERENCES public.posts(id) ON DELETE CASCADE,
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  PRIMARY KEY (post_id, user_id)
);
ALTER TABLE public.post_likes ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Post likes readable by all" ON public.post_likes;
CREATE POLICY "Post likes readable by all" ON public.post_likes FOR SELECT USING (true);
DROP POLICY IF EXISTS "Users can toggle post likes" ON public.post_likes;
CREATE POLICY "Users can toggle post likes" ON public.post_likes FOR ALL TO authenticated USING (auth.uid() = user_id);

-- 3. Orders table — tracks purchases and reduces stock
CREATE TABLE IF NOT EXISTS public.orders (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  product_id UUID REFERENCES public.products(id) ON DELETE SET NULL,
  buyer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  seller_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  quantity INTEGER NOT NULL DEFAULT 1,
  total_price DECIMAL NOT NULL,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending','confirmed','delivered','cancelled')),
  size TEXT,
  notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Buyers and sellers can view own orders" ON public.orders;
CREATE POLICY "Buyers and sellers can view own orders" ON public.orders
  FOR SELECT TO authenticated
  USING (auth.uid() = buyer_id OR auth.uid() = seller_id);
DROP POLICY IF EXISTS "Buyers can create orders" ON public.orders;
CREATE POLICY "Buyers can create orders" ON public.orders
  FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = buyer_id);

-- 4. Function: decrement stock when order is placed
CREATE OR REPLACE FUNCTION public.decrement_stock()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.products
  SET stock_quantity = GREATEST(0, stock_quantity - NEW.quantity)
  WHERE id = NEW.product_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_order_placed ON public.orders;
CREATE TRIGGER on_order_placed
  AFTER INSERT ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.decrement_stock();

-- Fix posts.media_type NOT NULL constraint
-- Run in Supabase SQL Editor
DO $$
BEGIN
  -- Add media_type column if missing
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='posts' AND column_name='media_type') THEN
    ALTER TABLE public.posts ADD COLUMN media_type TEXT NOT NULL DEFAULT 'text';
  ELSE
    -- If column exists but has NOT NULL without default, add default
    ALTER TABLE public.posts ALTER COLUMN media_type SET DEFAULT 'text';
    -- Fill any existing NULLs
    UPDATE public.posts SET media_type = 'text' WHERE media_type IS NULL;
  END IF;
END $$;

-- ============================================================
-- WEB APP MIGRATIONS � Added by Linka Web (2026)
-- New tables: services, seller_applications (updated),
-- promotion_requests, admin_settings, product views
-- Safe to re-run.
-- ============================================================

-- -- Product views column ----------------------------------------------
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS views INTEGER DEFAULT 0;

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

-- -- Services table -----------------------------------------------------
CREATE TABLE IF NOT EXISTS public.services (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  seller_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  title TEXT NOT NULL,
  description TEXT,
  category TEXT,
  price DECIMAL,
  image_url TEXT,
  phone TEXT,
  location TEXT,
  views INTEGER DEFAULT 0,
  is_active BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_services_category ON public.services(category);
CREATE INDEX IF NOT EXISTS idx_services_seller ON public.services(seller_id);
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Services readable by all" ON public.services;
CREATE POLICY "Services readable by all" ON public.services FOR SELECT USING (true);
DROP POLICY IF EXISTS "Sellers manage own services" ON public.services;
CREATE POLICY "Sellers manage own services" ON public.services FOR ALL TO authenticated USING (auth.uid() = seller_id);
DROP POLICY IF EXISTS "Admins manage all services" ON public.services;
CREATE POLICY "Admins manage all services" ON public.services FOR ALL USING (public.is_admin());

-- -- Seller applications � new columns --------------------------------
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS business_type TEXT;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS business_location TEXT;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS start_option TEXT DEFAULT 'trial' CHECK (start_option IN ('trial', 'paid'));
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS trial_ends_at TIMESTAMPTZ;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS subscription_status TEXT DEFAULT 'inactive';

-- -- Profile subscription fields ---------------------------------------
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS seller_trial_ends_at TIMESTAMPTZ;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS seller_subscription_status TEXT DEFAULT 'inactive';
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS seller_is_active BOOLEAN DEFAULT FALSE;

-- -- Admin settings (seller fees) -------------------------------------
CREATE TABLE IF NOT EXISTS public.admin_settings (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  key TEXT UNIQUE NOT NULL,
  value TEXT,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
INSERT INTO public.admin_settings (key, value) VALUES
  ('seller_setup_fee',    '10000'),
  ('seller_monthly_fee',  '5000'),
  ('seller_trial_days',   '15'),
  ('payment_method',      'MTN MoMo / Airtel Money'),
  ('payment_account',     '0788000000'),
  ('payment_name',        'Linka App Ltd')
ON CONFLICT (key) DO NOTHING;
ALTER TABLE public.admin_settings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Anyone can read settings" ON public.admin_settings;
CREATE POLICY "Anyone can read settings" ON public.admin_settings FOR SELECT USING (true);
DROP POLICY IF EXISTS "Only admins change settings" ON public.admin_settings;
CREATE POLICY "Only admins change settings" ON public.admin_settings FOR ALL USING (public.is_admin());

-- -- Promotion requests ------------------------------------------------
CREATE TABLE IF NOT EXISTS public.promotion_requests (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  product_id UUID REFERENCES public.products(id) ON DELETE CASCADE,
  seller_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
  admin_note TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_promo_req_product ON public.promotion_requests(product_id);
ALTER TABLE public.promotion_requests ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Sellers see own requests" ON public.promotion_requests;
CREATE POLICY "Sellers see own requests" ON public.promotion_requests FOR SELECT USING (auth.uid() = seller_id);
DROP POLICY IF EXISTS "Sellers submit requests" ON public.promotion_requests;
CREATE POLICY "Sellers submit requests" ON public.promotion_requests FOR INSERT TO authenticated WITH CHECK (auth.uid() = seller_id);
DROP POLICY IF EXISTS "Admins manage promotion requests" ON public.promotion_requests;
CREATE POLICY "Admins manage promotion requests" ON public.promotion_requests FOR ALL USING (public.is_admin());

-- -- Web orders � additional columns ----------------------------------
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS buyer_name TEXT;
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS delivery_option TEXT;
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS total_price DECIMAL;
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS note TEXT;
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS payment_method TEXT DEFAULT 'Cash on Delivery';
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS seller_deleted_at TIMESTAMPTZ;

-- -- Approve seller function -------------------------------------------
CREATE OR REPLACE FUNCTION approve_seller_application(app_id UUID)
RETURNS void AS $$
DECLARE
  app RECORD;
  trial_days INTEGER;
BEGIN
  SELECT * INTO app FROM public.seller_applications WHERE id = app_id;
  SELECT CAST(value AS INTEGER) INTO trial_days FROM public.admin_settings WHERE key = 'seller_trial_days';
  trial_days := COALESCE(trial_days, 15);
  UPDATE public.seller_applications SET
    status = 'approved',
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

-- -- Realtime for new tables --------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND tablename='services') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.services;
  END IF;
EXCEPTION WHEN OTHERS THEN END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND tablename='promotion_requests') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.promotion_requests;
  END IF;
EXCEPTION WHEN OTHERS THEN END $$;

-- Refresh PostgREST cache
NOTIFY pgrst, 'reload schema';

-- ============================================================
-- MIGRATION 004 — Hotel Management + seller_applications fix
-- Added: 2026-12-16
-- Safe to re-run on existing Supabase projects.
-- ============================================================

-- ── Fix: seller_applications — ensure ALL columns exist ─────────────
-- Guards against partial migration state where only some migrations ran.
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS description        TEXT;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS business_name      TEXT;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS business_type      TEXT;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS phone              TEXT;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS location           TEXT;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS admin_note         TEXT;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS start_option       TEXT DEFAULT 'trial';
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS trial_ends_at      TIMESTAMPTZ;
ALTER TABLE public.seller_applications ADD COLUMN IF NOT EXISTS subscription_status TEXT DEFAULT 'inactive';

-- Allow users to update (re-submit) their own application
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'seller_applications' AND policyname = 'Users can update own application'
  ) THEN
    CREATE POLICY "Users can update own application" ON public.seller_applications
      FOR UPDATE TO authenticated USING (auth.uid() = user_id);
  END IF;
END $$;

-- ── Extend services table for Hotel Management ───────────────────────
ALTER TABLE public.services ADD COLUMN IF NOT EXISTS latitude   DECIMAL;
ALTER TABLE public.services ADD COLUMN IF NOT EXISTS longitude  DECIMAL;
ALTER TABLE public.services ADD COLUMN IF NOT EXISTS room_type  TEXT;
ALTER TABLE public.services ADD COLUMN IF NOT EXISTS price_unit TEXT DEFAULT 'service';
-- price_unit = 'per_night' for Hotel Management, 'service' for all others

-- ── Hotel bookings table ─────────────────────────────────────────────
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

CREATE INDEX IF NOT EXISTS idx_hotel_bookings_service ON public.hotel_bookings(service_id);
CREATE INDEX IF NOT EXISTS idx_hotel_bookings_seller  ON public.hotel_bookings(seller_id);
CREATE INDEX IF NOT EXISTS idx_hotel_bookings_buyer   ON public.hotel_bookings(buyer_id);

ALTER TABLE public.hotel_bookings ENABLE ROW LEVEL SECURITY;

-- Sellers see bookings for their rooms
DROP POLICY IF EXISTS "Sellers see own hotel bookings" ON public.hotel_bookings;
CREATE POLICY "Sellers see own hotel bookings" ON public.hotel_bookings
  FOR SELECT USING (auth.uid() = seller_id);

-- Buyers see their own bookings
DROP POLICY IF EXISTS "Buyers see own hotel bookings" ON public.hotel_bookings;
CREATE POLICY "Buyers see own hotel bookings" ON public.hotel_bookings
  FOR SELECT USING (auth.uid() = buyer_id);

-- Anyone (including unauthenticated) can submit a booking request
DROP POLICY IF EXISTS "Anyone can submit hotel booking" ON public.hotel_bookings;
CREATE POLICY "Anyone can submit hotel booking" ON public.hotel_bookings
  FOR INSERT WITH CHECK (true);

-- Sellers can confirm/cancel bookings for their rooms
DROP POLICY IF EXISTS "Sellers update hotel booking status" ON public.hotel_bookings;
CREATE POLICY "Sellers update hotel booking status" ON public.hotel_bookings
  FOR UPDATE TO authenticated USING (auth.uid() = seller_id);

-- ── Service orders ──────────────────────────────────────────────────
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

-- Admins manage everything
DROP POLICY IF EXISTS "Admins manage all hotel bookings" ON public.hotel_bookings;
CREATE POLICY "Admins manage all hotel bookings" ON public.hotel_bookings
  FOR ALL USING (public.is_admin());

-- ── Trigger: notify seller of new hotel booking ─────────────────────
CREATE OR REPLACE FUNCTION public.handle_new_hotel_booking()
RETURNS TRIGGER AS $$
DECLARE
  buyer_name TEXT;
BEGIN
  buyer_name := NEW.buyer_name;
  IF NEW.seller_id IS NOT NULL THEN
    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    VALUES (
      NEW.seller_id,
      COALESCE(NEW.buyer_id, NEW.seller_id),
      'booking_status',
      'New Hotel Booking',
      COALESCE(buyer_name, 'Someone') || ' booked your room for ' || NEW.check_in || ' – ' || NEW.check_out,
      NEW.id::TEXT
    );
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_hotel_booking_created ON public.hotel_bookings;
CREATE TRIGGER on_hotel_booking_created
  AFTER INSERT ON public.hotel_bookings
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_hotel_booking();

-- ── Trigger: notify buyer when booking status changes ───────────────
CREATE OR REPLACE FUNCTION public.handle_hotel_booking_status_change()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.status <> NEW.status AND NEW.buyer_id IS NOT NULL THEN
    INSERT INTO public.notifications (user_id, actor_id, type, title, subtitle, reference_id)
    VALUES (
      NEW.buyer_id,
      COALESCE(NEW.seller_id, NEW.buyer_id),
      'booking_status',
      'Booking ' || INITCAP(NEW.status),
      'Your hotel booking for ' || NEW.check_in || ' has been ' || NEW.status,
      NEW.id::TEXT
    );
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_hotel_booking_status_changed ON public.hotel_bookings;
CREATE TRIGGER on_hotel_booking_status_changed
  AFTER UPDATE ON public.hotel_bookings
  FOR EACH ROW EXECUTE FUNCTION public.handle_hotel_booking_status_change();

-- ── Realtime for hotel_bookings ──────────────────────────────────────
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname='supabase_realtime' AND tablename='hotel_bookings') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.hotel_bookings;
  END IF;
EXCEPTION WHEN OTHERS THEN END $$;

-- Refresh PostgREST schema cache
NOTIFY pgrst, 'reload schema';

-- ============================================================
-- MIGRATION 005 — Seller business_type on profiles
-- Copies business_type from seller_applications → profiles
-- so it is available in a single profiles select.
-- ============================================================

-- Add column to profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS business_type TEXT;

-- Back-fill from approved seller applications
UPDATE public.profiles p
SET business_type = sa.business_type
FROM public.seller_applications sa
WHERE sa.user_id = p.id
  AND sa.status = 'approved'
  AND sa.business_type IS NOT NULL;

-- Keep it in sync when admin approves an application:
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

-- Also set it immediately when a new application is submitted (for admins who approve instantly)
CREATE OR REPLACE FUNCTION public.cache_business_type_on_apply()
RETURNS TRIGGER AS $$
BEGIN
  -- Update profiles with the latest business_type from any application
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

-- Keep profile business_type in sync when a seller re-applies with a new type.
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

-- Refresh PostgREST schema cache
NOTIFY pgrst, 'reload schema';

-- ============================================================
-- MIGRATION 006 -- orders.selected_image
-- Stores the specific product photo the buyer chose when ordering
-- ============================================================
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS selected_image TEXT;

NOTIFY pgrst, 'reload schema';

-- ============================================================
-- MIGRATION 010 — Require a seller listing before posting
-- ============================================================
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
