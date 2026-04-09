-- Create profiles table for user data
CREATE TABLE public.profiles (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT,
  avatar_url TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Enable RLS
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- RLS Policies for profiles
CREATE POLICY "Users can view their own profile" 
ON public.profiles FOR SELECT 
USING (auth.uid() = user_id);

CREATE POLICY "Users can insert their own profile" 
ON public.profiles FOR INSERT 
WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own profile" 
ON public.profiles FOR UPDATE 
USING (auth.uid() = user_id);

-- Function to handle new user signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (user_id, full_name)
  VALUES (new.id, new.raw_user_meta_data ->> 'full_name');
  RETURN new;
END;
$$;

-- Trigger to create profile on signup
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Function to update timestamps
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SET search_path = public;

-- Trigger for profile timestamp updates
CREATE TRIGGER update_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();
-- Create enum for will types
CREATE TYPE public.will_type AS ENUM ('audio', 'video', 'chat', 'text');

-- Create enum for will status
CREATE TYPE public.will_status AS ENUM ('draft', 'in_progress', 'review', 'completed');

-- Create enum for asset categories
CREATE TYPE public.asset_category AS ENUM ('property', 'investment', 'bank_account', 'vehicle', 'jewelry', 'digital_asset', 'insurance', 'business', 'other');

-- Create wills table
CREATE TABLE public.wills (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL DEFAULT 'My Will',
  type public.will_type NOT NULL DEFAULT 'text',
  status public.will_status NOT NULL DEFAULT 'draft',
  content TEXT,
  audio_url TEXT,
  video_url TEXT,
  transcript TEXT,
  notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create recipients table (beneficiaries)
CREATE TABLE public.recipients (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  email TEXT,
  phone TEXT,
  relationship TEXT,
  address TEXT,
  is_verified BOOLEAN NOT NULL DEFAULT false,
  verification_code TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create assets table
CREATE TABLE public.assets (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  will_id UUID REFERENCES public.wills(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  category public.asset_category NOT NULL DEFAULT 'other',
  description TEXT,
  estimated_value DECIMAL(15, 2),
  currency TEXT DEFAULT 'USD',
  location TEXT,
  documents_url TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now()
);

-- Create asset allocations table (links assets to recipients)
CREATE TABLE public.asset_allocations (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  asset_id UUID NOT NULL REFERENCES public.assets(id) ON DELETE CASCADE,
  recipient_id UUID NOT NULL REFERENCES public.recipients(id) ON DELETE CASCADE,
  allocation_percentage DECIMAL(5, 2) NOT NULL CHECK (allocation_percentage > 0 AND allocation_percentage <= 100),
  notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT now(),
  UNIQUE(asset_id, recipient_id)
);

-- Enable RLS on all tables
ALTER TABLE public.wills ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.recipients ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.asset_allocations ENABLE ROW LEVEL SECURITY;

-- RLS Policies for wills
CREATE POLICY "Users can view their own wills" ON public.wills
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can create their own wills" ON public.wills
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own wills" ON public.wills
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own wills" ON public.wills
  FOR DELETE USING (auth.uid() = user_id);

-- RLS Policies for recipients
CREATE POLICY "Users can view their own recipients" ON public.recipients
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can create their own recipients" ON public.recipients
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own recipients" ON public.recipients
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own recipients" ON public.recipients
  FOR DELETE USING (auth.uid() = user_id);

-- RLS Policies for assets
CREATE POLICY "Users can view their own assets" ON public.assets
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can create their own assets" ON public.assets
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own assets" ON public.assets
  FOR UPDATE USING (auth.uid() = user_id);

CREATE POLICY "Users can delete their own assets" ON public.assets
  FOR DELETE USING (auth.uid() = user_id);

-- RLS Policies for asset_allocations (users can manage allocations for their own assets)
CREATE POLICY "Users can view allocations for their assets" ON public.asset_allocations
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.assets WHERE assets.id = asset_allocations.asset_id AND assets.user_id = auth.uid())
  );

CREATE POLICY "Users can create allocations for their assets" ON public.asset_allocations
  FOR INSERT WITH CHECK (
    EXISTS (SELECT 1 FROM public.assets WHERE assets.id = asset_allocations.asset_id AND assets.user_id = auth.uid())
  );

CREATE POLICY "Users can update allocations for their assets" ON public.asset_allocations
  FOR UPDATE USING (
    EXISTS (SELECT 1 FROM public.assets WHERE assets.id = asset_allocations.asset_id AND assets.user_id = auth.uid())
  );

CREATE POLICY "Users can delete allocations for their assets" ON public.asset_allocations
  FOR DELETE USING (
    EXISTS (SELECT 1 FROM public.assets WHERE assets.id = asset_allocations.asset_id AND assets.user_id = auth.uid())
  );

-- Create triggers for updated_at timestamps
CREATE TRIGGER update_wills_updated_at
  BEFORE UPDATE ON public.wills
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_recipients_updated_at
  BEFORE UPDATE ON public.recipients
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_assets_updated_at
  BEFORE UPDATE ON public.assets
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- Create indexes for better performance
CREATE INDEX idx_wills_user_id ON public.wills(user_id);
CREATE INDEX idx_recipients_user_id ON public.recipients(user_id);
CREATE INDEX idx_assets_user_id ON public.assets(user_id);
CREATE INDEX idx_assets_will_id ON public.assets(will_id);
CREATE INDEX idx_asset_allocations_asset_id ON public.asset_allocations(asset_id);
CREATE INDEX idx_asset_allocations_recipient_id ON public.asset_allocations(recipient_id);
-- Create a storage bucket for asset documents
INSERT INTO storage.buckets (id, name, public)
VALUES ('asset-documents', 'asset-documents', false);

-- Allow authenticated users to upload their own documents
CREATE POLICY "Users can upload their own asset documents"
ON storage.objects
FOR INSERT
WITH CHECK (
  bucket_id = 'asset-documents' 
  AND auth.uid()::text = (storage.foldername(name))[1]
);

-- Allow users to view their own documents
CREATE POLICY "Users can view their own asset documents"
ON storage.objects
FOR SELECT
USING (
  bucket_id = 'asset-documents' 
  AND auth.uid()::text = (storage.foldername(name))[1]
);

-- Allow users to delete their own documents
CREATE POLICY "Users can delete their own asset documents"
ON storage.objects
FOR DELETE
USING (
  bucket_id = 'asset-documents' 
  AND auth.uid()::text = (storage.foldername(name))[1]
);
-- Fix security issues in handle_new_user() function
-- This migration addresses:
-- 1. search_path security vulnerability
-- 2. Input validation and sanitization
-- 3. Explicit schema qualification
-- 4. Length limits and validation

-- Drop the existing function and trigger
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
DROP FUNCTION IF EXISTS public.handle_new_user();

-- Create a more secure version of handle_new_user()
-- Using search_path = '' prevents search_path injection attacks
-- Explicitly qualifying all schema references
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''  -- Empty search_path prevents injection attacks
AS $$
DECLARE
  v_full_name TEXT;
  v_user_id UUID;
BEGIN
  -- Validate that we have a user ID
  v_user_id := NEW.id;
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'User ID cannot be null';
  END IF;

  -- Extract and validate full_name from metadata
  -- Limit to 100 characters to prevent abuse
  IF NEW.raw_user_meta_data IS NOT NULL AND NEW.raw_user_meta_data ? 'full_name' THEN
    v_full_name := NEW.raw_user_meta_data->>'full_name';
    
    -- Validate length (max 100 characters)
    IF v_full_name IS NOT NULL AND length(v_full_name) > 100 THEN
      v_full_name := left(v_full_name, 100);
    END IF;
    
    -- Basic sanitization: remove null bytes and control characters
    IF v_full_name IS NOT NULL THEN
      v_full_name := regexp_replace(v_full_name, E'[\\x00-\\x1F]', '', 'g');
      -- Trim whitespace
      v_full_name := trim(v_full_name);
      -- If empty after sanitization, set to NULL
      IF v_full_name = '' THEN
        v_full_name := NULL;
      END IF;
    END IF;
  ELSE
    v_full_name := NULL;
  END IF;

  -- Insert into profiles table with explicit schema qualification
  -- Only insert if profile doesn't already exist (defense in depth)
  INSERT INTO public.profiles (user_id, full_name)
  VALUES (v_user_id, v_full_name)
  ON CONFLICT (user_id) DO NOTHING;  -- Prevent duplicate profile creation

  RETURN NEW;
EXCEPTION
  WHEN OTHERS THEN
    -- Log error but don't fail the user creation
    -- This prevents malicious input from blocking legitimate signups
    RAISE WARNING 'Error creating profile for user %: %', v_user_id, SQLERRM;
    RETURN NEW;
END;
$$;

-- Recreate the trigger
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW 
  EXECUTE FUNCTION public.handle_new_user();

-- Grant execute permission only to authenticated users (via trigger)
-- The function itself runs as SECURITY DEFINER, but the trigger
-- ensures it only runs on legitimate user creation events
COMMENT ON FUNCTION public.handle_new_user() IS 
'Securely creates a user profile when a new user signs up. Uses empty search_path to prevent injection attacks and validates all inputs.';

-- Also fix the update_updated_at_column function for consistency
-- Drop and recreate with secure search_path
DROP TRIGGER IF EXISTS update_profiles_updated_at ON public.profiles;
-- DROP FUNCTION IF EXISTS public.update_updated_at_column();

CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''  -- Empty search_path for security
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

-- Recreate the trigger
CREATE TRIGGER update_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.update_updated_at_column();

COMMENT ON FUNCTION public.update_updated_at_column() IS 
'Securely updates the updated_at timestamp. Uses empty search_path to prevent injection attacks.';
-- Create a function to verify recipients using verification code
-- This function bypasses RLS to allow recipients to verify themselves
CREATE OR REPLACE FUNCTION public.verify_recipient(
  recipient_id_param UUID,
  verification_code_param TEXT
)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  recipient_record RECORD;
  result JSON;
BEGIN
  -- Input validation
  IF recipient_id_param IS NULL OR verification_code_param IS NULL OR verification_code_param = '' THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Missing required parameters'
    );
  END IF;

  -- Find recipient with matching ID and verification code
  SELECT 
    id,
    full_name,
    email,
    is_verified,
    verification_code
  INTO recipient_record
  FROM public.recipients
  WHERE id = recipient_id_param
    AND verification_code = verification_code_param;

  -- Check if recipient was found
  IF NOT FOUND THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Invalid verification code or recipient ID'
    );
  END IF;

  -- Check if already verified
  IF recipient_record.is_verified THEN
    RETURN json_build_object(
      'success', true,
      'message', 'Recipient already verified',
      'recipient_name', recipient_record.full_name
    );
  END IF;

  -- Update recipient as verified
  UPDATE public.recipients
  SET 
    is_verified = true,
    updated_at = NOW()
  WHERE id = recipient_id_param
    AND verification_code = verification_code_param;

  -- Return success
  RETURN json_build_object(
    'success', true,
    'message', 'Recipient verified successfully',
    'recipient_name', recipient_record.full_name
  );
END;
$$;

-- Grant execute permission to authenticated and anon users
-- This allows recipients to verify themselves without being logged in
GRANT EXECUTE ON FUNCTION public.verify_recipient(UUID, TEXT) TO anon, authenticated;

-- Add comment
COMMENT ON FUNCTION public.verify_recipient(UUID, TEXT) IS 
'Verifies a recipient using their verification code. Bypasses RLS to allow recipients to verify themselves via email link.';
-- Add security fields for recipient verification
-- This migration adds code hashing, expiration, and rate limiting

-- Enable pgcrypto extension for hashing functions
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Add new columns for secure verification
ALTER TABLE public.recipients
  ADD COLUMN IF NOT EXISTS verification_code_hash TEXT,
  ADD COLUMN IF NOT EXISTS verification_code_expires_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN IF NOT EXISTS verification_attempts INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS last_verification_attempt_at TIMESTAMP WITH TIME ZONE;

-- Create index for faster lookups
CREATE INDEX IF NOT EXISTS idx_recipients_verification_code_hash 
  ON public.recipients(verification_code_hash) 
  WHERE verification_code_hash IS NOT NULL;

-- Create index for expiration cleanup
CREATE INDEX IF NOT EXISTS idx_recipients_verification_expires 
  ON public.recipients(verification_code_expires_at) 
  WHERE verification_code_expires_at IS NOT NULL;

-- Function to hash verification codes using pgcrypto
-- This will be used by the send-verification-email function
CREATE OR REPLACE FUNCTION public.hash_verification_code(code TEXT)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Use pgcrypto's crypt function with bcrypt
  -- Note: In production, you might want to use a more secure method
  -- For now, we'll use a simple SHA-256 hash (PostgreSQL doesn't have bcrypt by default)
  RETURN encode(digest(code, 'sha256'), 'hex');
END;
$$;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION public.hash_verification_code(TEXT) TO authenticated, anon;

-- Update verify_recipient function with security features
CREATE OR REPLACE FUNCTION public.verify_recipient(
  recipient_id_param UUID,
  verification_code_param TEXT
)
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  recipient_record RECORD;
  hashed_code TEXT;
  max_attempts INTEGER := 5;
  rate_limit_window INTERVAL := '1 hour';
  attempts_reset_time TIMESTAMP WITH TIME ZONE;
BEGIN
  -- Input validation
  IF recipient_id_param IS NULL OR verification_code_param IS NULL OR verification_code_param = '' THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Missing required parameters',
      'error_code', 'MISSING_PARAMETERS'
    );
  END IF;

  -- Hash the provided verification code
  hashed_code := encode(digest(verification_code_param, 'sha256'), 'hex');

  -- Find recipient with matching ID
  SELECT 
    id,
    full_name,
    email,
    is_verified,
    verification_code_hash,
    verification_code_expires_at,
    verification_attempts,
    last_verification_attempt_at
  INTO recipient_record
  FROM public.recipients
  WHERE id = recipient_id_param;

  -- Check if recipient was found
  IF NOT FOUND THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Invalid recipient ID',
      'error_code', 'INVALID_RECIPIENT'
    );
  END IF;

  -- Check if already verified
  IF recipient_record.is_verified THEN
    RETURN json_build_object(
      'success', true,
      'message', 'Recipient already verified',
      'recipient_name', recipient_record.full_name
    );
  END IF;

  -- Check if verification code hash exists
  IF recipient_record.verification_code_hash IS NULL THEN
    RETURN json_build_object(
      'success', false,
      'error', 'No verification code found for this recipient',
      'error_code', 'NO_VERIFICATION_CODE'
    );
  END IF;

  -- Check expiration
  IF recipient_record.verification_code_expires_at IS NOT NULL 
     AND recipient_record.verification_code_expires_at < NOW() THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Verification code has expired',
      'error_code', 'CODE_EXPIRED'
    );
  END IF;

  -- Rate limiting: Check if attempts should be reset
  attempts_reset_time := recipient_record.last_verification_attempt_at + rate_limit_window;
  
  IF recipient_record.last_verification_attempt_at IS NULL 
     OR attempts_reset_time < NOW() THEN
    -- Reset attempts if rate limit window has passed
    UPDATE public.recipients
    SET verification_attempts = 0
    WHERE id = recipient_id_param;
    recipient_record.verification_attempts := 0;
  END IF;

  -- Check if rate limit exceeded
  IF recipient_record.verification_attempts >= max_attempts THEN
    RETURN json_build_object(
      'success', false,
      'error', 'Too many verification attempts. Please try again later.',
      'error_code', 'RATE_LIMIT_EXCEEDED',
      'retry_after', EXTRACT(EPOCH FROM (attempts_reset_time - NOW()))::INTEGER
    );
  END IF;

  -- Verify the code hash matches
  IF recipient_record.verification_code_hash != hashed_code THEN
    -- Increment attempts and update last attempt time
    UPDATE public.recipients
    SET 
      verification_attempts = verification_attempts + 1,
      last_verification_attempt_at = NOW()
    WHERE id = recipient_id_param;

    RETURN json_build_object(
      'success', false,
      'error', 'Invalid verification code',
      'error_code', 'INVALID_CODE',
      'attempts_remaining', GREATEST(0, max_attempts - recipient_record.verification_attempts - 1)
    );
  END IF;

  -- Code is valid - verify the recipient
  UPDATE public.recipients
  SET 
    is_verified = true,
    verification_attempts = 0,
    last_verification_attempt_at = NULL,
    updated_at = NOW()
  WHERE id = recipient_id_param
    AND verification_code_hash = hashed_code;

  -- Return success
  RETURN json_build_object(
    'success', true,
    'message', 'Recipient verified successfully',
    'recipient_name', recipient_record.full_name
  );
END;
$$;

-- Grant execute permission
GRANT EXECUTE ON FUNCTION public.verify_recipient(UUID, TEXT) TO anon, authenticated;

-- Add comment
COMMENT ON FUNCTION public.verify_recipient(UUID, TEXT) IS 
'Verifies a recipient using their verification code with security features: code hashing, expiration checking, and rate limiting.';

-- Add comment for hash function
COMMENT ON FUNCTION public.hash_verification_code(TEXT) IS 
'Hashes a verification code using SHA-256. Used for secure code storage.';
-- Add image_url column to recipients table for storing recipient profile images
ALTER TABLE public.recipients
  ADD COLUMN IF NOT EXISTS image_url TEXT;

-- Add comment
COMMENT ON COLUMN public.recipients.image_url IS 'URL to the recipient profile image stored in Supabase storage';
-- Create reminders table for scheduling periodic will review reminders
CREATE TABLE IF NOT EXISTS public.reminders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  description TEXT,
  reminder_type TEXT NOT NULL DEFAULT 'general' CHECK (reminder_type IN ('review_will', 'update_assets', 'check_recipients', 'security_check', 'general')),
  frequency TEXT NOT NULL DEFAULT 'monthly' CHECK (frequency IN ('daily', 'weekly', 'monthly', 'quarterly', 'yearly')),
  next_reminder_date DATE NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT true,
  email_notification BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Create index for faster queries
CREATE INDEX IF NOT EXISTS reminders_user_id_idx ON public.reminders(user_id);
CREATE INDEX IF NOT EXISTS reminders_next_reminder_date_idx ON public.reminders(next_reminder_date);
CREATE INDEX IF NOT EXISTS reminders_is_active_idx ON public.reminders(is_active);

-- Enable RLS
ALTER TABLE public.reminders ENABLE ROW LEVEL SECURITY;

-- RLS Policies
-- Users can only see their own reminders
CREATE POLICY "Users can view their own reminders"
  ON public.reminders
  FOR SELECT
  USING (auth.uid() = user_id);

-- Users can insert their own reminders
CREATE POLICY "Users can insert their own reminders"
  ON public.reminders
  FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- Users can update their own reminders
CREATE POLICY "Users can update their own reminders"
  ON public.reminders
  FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- Users can delete their own reminders
CREATE POLICY "Users can delete their own reminders"
  ON public.reminders
  FOR DELETE
  USING (auth.uid() = user_id);

-- Create function to update updated_at timestamp
CREATE OR REPLACE FUNCTION public.update_reminders_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- Create trigger for updated_at
CREATE TRIGGER update_reminders_updated_at
  BEFORE UPDATE ON public.reminders
  FOR EACH ROW
  EXECUTE FUNCTION public.update_reminders_updated_at();

-- Add comments
COMMENT ON TABLE public.reminders IS 'Stores user reminders for periodic will reviews and updates';
COMMENT ON COLUMN public.reminders.reminder_type IS 'Type of reminder: review_will, update_assets, check_recipients, security_check, or general';
COMMENT ON COLUMN public.reminders.frequency IS 'How often the reminder should repeat: daily, weekly, monthly, quarterly, or yearly';
COMMENT ON COLUMN public.reminders.next_reminder_date IS 'The next date when this reminder should trigger';
COMMENT ON COLUMN public.reminders.is_active IS 'Whether the reminder is currently active';
COMMENT ON COLUMN public.reminders.email_notification IS 'Whether to send email notifications for this reminder';
-- Admin emails: list of emails that are allowed to access admin panel (used in RLS)
CREATE TABLE public.admin_emails (
  email text PRIMARY KEY,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Only the admin can read their own row (for client-side isAdmin check)
ALTER TABLE public.admin_emails ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Admin can read own email"
  ON public.admin_emails FOR SELECT
  USING (email = (auth.jwt() ->> 'email'));

-- Insert default admin (user must create this user in Supabase Auth)
INSERT INTO public.admin_emails (email) VALUES ('admin@legacywallet.com')
ON CONFLICT (email) DO NOTHING;

-- Login activity: one row per sign-in (for "who logged in today" reports)
CREATE TABLE public.login_activity (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  email text,
  logged_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_login_activity_logged_at ON public.login_activity(logged_at DESC);
CREATE INDEX idx_login_activity_user_id ON public.login_activity(user_id);

ALTER TABLE public.login_activity ENABLE ROW LEVEL SECURITY;

-- Authenticated users can insert their own login record
CREATE POLICY "Users can insert own login"
  ON public.login_activity FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- Only admins can read all login activity
CREATE POLICY "Admins can read all login activity"
  ON public.login_activity FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.admin_emails
      WHERE email = (auth.jwt() ->> 'email')
    )
  );

-- Allow admins to select all profiles (for "accounts created this week" and reports)
CREATE POLICY "Admins can read all profiles"
  ON public.profiles FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.admin_emails
      WHERE email = (auth.jwt() ->> 'email')
    )
  );
-- Add email and phone to profiles so admin can see complete user details
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS email text,
  ADD COLUMN IF NOT EXISTS phone text;

-- Backfill existing profiles from auth.users (run with sufficient privileges)
UPDATE public.profiles p
SET
  email = COALESCE(p.email, u.email),
  phone = COALESCE(p.phone, u.raw_user_meta_data->>'phone')
FROM auth.users u
WHERE p.user_id = u.id;

-- Update handle_new_user to set email and phone on new signups
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
DROP FUNCTION IF EXISTS public.handle_new_user();

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_full_name TEXT;
  v_email TEXT;
  v_phone TEXT;
  v_user_id UUID;
BEGIN
  v_user_id := NEW.id;
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'User ID cannot be null';
  END IF;

  -- Email from auth.users (max 255)
  IF NEW.email IS NOT NULL AND length(NEW.email) > 0 THEN
    v_email := left(trim(NEW.email), 255);
  ELSE
    v_email := NULL;
  END IF;

  -- Phone from metadata
  IF NEW.raw_user_meta_data IS NOT NULL AND NEW.raw_user_meta_data ? 'phone' THEN
    v_phone := NEW.raw_user_meta_data->>'phone';
    IF v_phone IS NOT NULL AND length(v_phone) > 50 THEN
      v_phone := left(v_phone, 50);
    END IF;
  ELSE
    v_phone := NULL;
  END IF;

  -- Full name from metadata
  IF NEW.raw_user_meta_data IS NOT NULL AND NEW.raw_user_meta_data ? 'full_name' THEN
    v_full_name := NEW.raw_user_meta_data->>'full_name';
    IF v_full_name IS NOT NULL AND length(v_full_name) > 100 THEN
      v_full_name := left(v_full_name, 100);
    END IF;
    IF v_full_name IS NOT NULL THEN
      v_full_name := regexp_replace(trim(v_full_name), E'[\\x00-\\x1F]', '', 'g');
      IF v_full_name = '' THEN
        v_full_name := NULL;
      END IF;
    END IF;
  ELSE
    v_full_name := NULL;
  END IF;

  INSERT INTO public.profiles (user_id, full_name, email, phone)
  VALUES (v_user_id, v_full_name, v_email, v_phone)
  ON CONFLICT (user_id) DO NOTHING;

  RETURN NEW;
EXCEPTION
  WHEN OTHERS THEN
    RAISE WARNING 'Error creating profile for user %: %', v_user_id, SQLERRM;
    RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

COMMENT ON FUNCTION public.handle_new_user() IS
'Creates user profile with full_name, email, phone on signup. Used for admin panel complete user details.';
-- Ensure admin RLS works regardless of email case (JWT email may differ from admin_emails)
-- Drop and recreate policies to use LOWER() so admin can always read login_activity and profiles

DROP POLICY IF EXISTS "Admins can read all login activity" ON public.login_activity;
CREATE POLICY "Admins can read all login activity"
  ON public.login_activity FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.admin_emails
      WHERE LOWER(TRIM(email)) = LOWER(TRIM(auth.jwt() ->> 'email'))
    )
  );

DROP POLICY IF EXISTS "Admins can read all profiles" ON public.profiles;
CREATE POLICY "Admins can read all profiles"
  ON public.profiles FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.admin_emails
      WHERE LOWER(TRIM(email)) = LOWER(TRIM(auth.jwt() ->> 'email'))
    )
  );

-- Also allow admin to read own row in admin_emails (case-insensitive)
DROP POLICY IF EXISTS "Admin can read own email" ON public.admin_emails;
CREATE POLICY "Admin can read own email"
  ON public.admin_emails FOR SELECT
  USING (LOWER(TRIM(email)) = LOWER(TRIM(auth.jwt() ->> 'email')));
-- Fix "Could not load data": RLS on login_activity/profiles checks admin_emails,
-- but admin_emails has its own RLS, so the nested check can fail. Use a
-- SECURITY DEFINER function to check "is admin?" without being blocked by RLS.

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.admin_emails
    WHERE LOWER(TRIM(email)) = LOWER(TRIM(COALESCE(auth.jwt() ->> 'email', '')))
  );
$$;

COMMENT ON FUNCTION public.is_admin() IS 'Returns true if current user JWT email is in admin_emails. Used by RLS so admin panel can fetch data.';

GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_admin() TO service_role;

-- Use is_admin() in RLS so the check does not depend on admin_emails RLS
DROP POLICY IF EXISTS "Admins can read all login activity" ON public.login_activity;
CREATE POLICY "Admins can read all login activity"
  ON public.login_activity FOR SELECT
  USING (public.is_admin());

DROP POLICY IF EXISTS "Admins can read all profiles" ON public.profiles;
CREATE POLICY "Admins can read all profiles"
  ON public.profiles FOR SELECT
  USING (public.is_admin());

DROP POLICY IF EXISTS "Admin can read own email" ON public.admin_emails;
CREATE POLICY "Admin can read own email"
  ON public.admin_emails FOR SELECT
  USING (LOWER(TRIM(email)) = LOWER(TRIM(COALESCE(auth.jwt() ->> 'email', ''))));
-- Super Admin vs Admin: add role; only super admin can create/remove admins.
-- Super admin credentials (e.g. admin@legacywallet.com) → Super Admin Panel with Admin Settings.
-- Created admins → Admin Panel (same /admin but no Admin Settings in sidebar).

ALTER TABLE public.admin_emails
  ADD COLUMN IF NOT EXISTS role text NOT NULL DEFAULT 'admin';

ALTER TABLE public.admin_emails
  DROP CONSTRAINT IF EXISTS admin_emails_role_check;

ALTER TABLE public.admin_emails
  ADD CONSTRAINT admin_emails_role_check CHECK (role IN ('super_admin', 'admin'));

-- Set default super admin (run once; adjust email if needed)
UPDATE public.admin_emails
SET role = 'super_admin'
WHERE LOWER(TRIM(email)) = 'admin@legacywallet.com'
  AND NOT EXISTS (SELECT 1 FROM public.admin_emails WHERE role = 'super_admin');

DO $$
DECLARE
  first_email text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.admin_emails WHERE role = 'super_admin') THEN
    SELECT email INTO first_email FROM public.admin_emails LIMIT 1;
    IF first_email IS NOT NULL THEN
      UPDATE public.admin_emails SET role = 'super_admin' WHERE email = first_email;
    END IF;
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.admin_emails
    WHERE LOWER(TRIM(email)) = LOWER(TRIM(COALESCE(auth.jwt() ->> 'email', '')))
      AND role = 'super_admin'
  );
$$;

COMMENT ON FUNCTION public.is_super_admin() IS 'True if current user is super admin (can manage admins).';

GRANT EXECUTE ON FUNCTION public.is_super_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_super_admin() TO service_role;

-- All admins can read full admin list
DROP POLICY IF EXISTS "Admin can read own email" ON public.admin_emails;
DROP POLICY IF EXISTS "Admins can read all admin_emails" ON public.admin_emails;
CREATE POLICY "Admins can read all admin_emails"
  ON public.admin_emails FOR SELECT
  USING (public.is_admin());

-- Only super admin can insert (create admin)
DROP POLICY IF EXISTS "Super admin can insert admin_emails" ON public.admin_emails;
CREATE POLICY "Super admin can insert admin_emails"
  ON public.admin_emails FOR INSERT
  WITH CHECK (public.is_super_admin());

-- Only super admin can delete (remove admin)
DROP POLICY IF EXISTS "Super admin can delete admin_emails" ON public.admin_emails;
CREATE POLICY "Super admin can delete admin_emails"
  ON public.admin_emails FOR DELETE
  USING (public.is_super_admin());

-- Only super admin can update
DROP POLICY IF EXISTS "Super admin can update admin_emails" ON public.admin_emails;
CREATE POLICY "Super admin can update admin_emails"
  ON public.admin_emails FOR UPDATE
  USING (public.is_super_admin());
-- Ensure admin@legacywallet.com (from .env) is the one and only Super Admin.
UPDATE public.admin_emails SET role = 'admin' WHERE role = 'super_admin' AND LOWER(TRIM(email)) <> 'admin@legacywallet.com';
UPDATE public.admin_emails SET role = 'super_admin' WHERE LOWER(TRIM(email)) = 'admin@legacywallet.com';
INSERT INTO public.admin_emails (email, role) VALUES ('admin@legacywallet.com', 'super_admin')
ON CONFLICT (email) DO UPDATE SET role = 'super_admin';
