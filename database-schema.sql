-- ============================================
-- Force & Motion Quest — Database Schema
-- รัน SQL นี้ใน Supabase SQL Editor
-- ============================================

-- 1. ตารางเก็บโปรไฟล์ผู้ใช้ (เพิ่มข้อมูลจาก auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
  id          UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email       TEXT NOT NULL,
  full_name   TEXT,
  role        TEXT NOT NULL DEFAULT 'student' CHECK (role IN ('student', 'teacher')),
  avatar_url  TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. ตารางเก็บความก้าวหน้าการเรียน
CREATE TABLE IF NOT EXISTS public.lesson_progress (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  lesson_id   TEXT NOT NULL,
  level_id    INTEGER NOT NULL,
  completed   BOOLEAN NOT NULL DEFAULT false,
  score       INTEGER NOT NULL DEFAULT 0,
  quiz_passed BOOLEAN NOT NULL DEFAULT false,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(user_id, lesson_id)
);

-- 3. ตารางเก็บคะแนนเกม
CREATE TABLE IF NOT EXISTS public.game_scores (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  game_slug    TEXT NOT NULL,
  score       INTEGER NOT NULL DEFAULT 0,
  duration_sec INTEGER NOT NULL DEFAULT 0,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 4. ตารางเก็บค่าในห้องทดลอง
CREATE TABLE IF NOT EXISTS public.lab_sessions (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  lab_slug    TEXT NOT NULL,
  params      JSONB NOT NULL DEFAULT '{}',
  result      JSONB,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ============================================
-- Row Level Security (RLS)
-- ============================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lesson_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.game_scores ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lab_sessions ENABLE ROW LEVEL SECURITY;

-- โปรไฟล์: ผู้ใช้เห็นและแก้ของตัวเองได้ ครูเห็นทั้งหมดได้
CREATE POLICY "ผู้ใช้เห็นโปรไฟล์ตัวเอง" ON public.profiles
  FOR SELECT USING (auth.uid() = id);
CREATE POLICY "ผู้ใช้แก้โปรไฟล์ตัวเอง" ON public.profiles
  FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "ครูเห็นโปรไฟล์ทั้งหมด" ON public.profiles
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'teacher')
  );

-- ความก้าวหน้า: ผู้ใช้จัดการของตัวเอง ครูเห็นทั้งหมด
CREATE POLICY "ผู้ใช้เห็นความก้าวหน้าตัวเอง" ON public.lesson_progress
  FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "ผู้ใช้เพิ่มความก้าวหน้าตัวเอง" ON public.lesson_progress
  FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "ผู้ใช้แก้ความก้าวหน้าตัวเอง" ON public.lesson_progress
  FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "ครูเห็นความก้าวหน้าทั้งหมด" ON public.lesson_progress
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'teacher')
  );

-- คะแนนเกม: ผู้ใช้จัดการของตัวเอง ครูเห็นทั้งหมด
CREATE POLICY "ผู้ใช้เห็นคะแนนตัวเอง" ON public.game_scores
  FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "ผู้ใช้เพิ่มคะแนนตัวเอง" ON public.game_scores
  FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "ครูเห็นคะแนนทั้งหมด" ON public.game_scores
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.role = 'teacher')
  );

-- ห้องทดลอง: ผู้ใช้จัดการของตัวเอง
CREATE POLICY "ผู้ใช้เห็น lab ตัวเอง" ON public.lab_sessions
  FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "ผู้ใช้เพิ่ม lab ตัวเอง" ON public.lab_sessions
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- ============================================
-- Trigger: สร้างโปรไฟล์อัตโนมัติเมื่อสมัครสมาชิก
-- ============================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, role)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', NULL),
    COALESCE(NEW.raw_user_meta_data->>'role', 'student')
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================
-- Trigger: อัปเดต updated_at อัตโนมัติ
-- ============================================

CREATE OR REPLACE FUNCTION public.update_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();

CREATE OR REPLACE TRIGGER lesson_progress_updated_at
  BEFORE UPDATE ON public.lesson_progress
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at();
