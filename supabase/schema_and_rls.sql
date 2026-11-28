-- ============================================================================
-- MidnightChef — Supabase PostgreSQL Schema & Row Level Security (RLS)
-- Phase 2 Cloud Sync & Active Learning Database Blueprint
-- ============================================================================

-- 1. ตารางวัตถุดิบหลัก (Master Ingredients)
create table if not exists public.ingredients_master (
    id text primary key,
    yolo_class_id int unique,
    yolo_label text unique,
    name_th text not null,
    category text not null,
    icon text,
    created_at timestamptz default now()
);

-- 2. ตารางสูตรอาหาร (Recipes)
create table if not exists public.recipes (
    id text primary key,
    name_th text not null,
    subtitle_th text,
    image_url text,
    prep_time_minutes int not null default 5,
    cook_time_minutes int not null default 10,
    difficulty_level text not null default 'beginner',
    base_servings int not null default 1,
    is_one_pan boolean not null default false,
    required_equipment text[] not null default '{}',
    tags text[] not null default '{}',
    nutrition_per_serving jsonb not null,
    core_ingredients jsonb not null,
    pantry_ingredients jsonb not null,
    steps jsonb not null,
    taste_fixers jsonb not null default '[]',
    leftover_chain_recipe_ids text[] not null default '{}',
    is_published boolean not null default true,
    updated_at timestamptz default now()
);

-- 3. ตารางโปรไฟล์ครัวของผู้ใช้ (User Kitchen Profiles)
create table if not exists public.user_kitchen_profiles (
    user_id uuid primary key references auth.users(id) on delete cascade,
    pantry_ids text[] not null default '{}',
    equipment_ids text[] not null default '{}',
    favorite_recipe_ids text[] not null default '{}',
    updated_at timestamptz default now()
);

-- 4. ตารางเก็บ Log ตอนผู้ใช้แก้ Tag ที่ AI สแกนผิด (Active Learning Logs)
create table if not exists public.scan_feedback_logs (
    id uuid primary key default gen_random_uuid(),
    user_id uuid references auth.users(id) on delete set null,
    raw_detections jsonb not null,
    user_confirmed_ids text[] not null,
    image_storage_path text,
    created_at timestamptz default now()
);

-- ============================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================
alter table public.ingredients_master enable row level security;
alter table public.recipes enable row level security;
alter table public.user_kitchen_profiles enable row level security;
alter table public.scan_feedback_logs enable row level security;

-- Public Read-Only สำหรับตารางข้อมูลกลาง
create policy "Allow public read access on ingredients_master"
    on public.ingredients_master for select using (true);

create policy "Allow public read access on published recipes"
    on public.recipes for select using (is_published = true);

-- Own Data Only สำหรับข้อมูลครัวส่วนตัวของผู้ใช้
create policy "Users can view own kitchen profile"
    on public.user_kitchen_profiles for select
    using (auth.uid() = user_id);

create policy "Users can insert or update own kitchen profile"
    on public.user_kitchen_profiles for all
    using (auth.uid() = user_id)
    with check (auth.uid() = user_id);

-- Own Data Only สำหรับการส่ง Active Learning Feedback Log
create policy "Users can insert own scan feedback logs"
    on public.scan_feedback_logs for insert
    with check (auth.uid() = user_id);

create policy "Users can view own scan feedback logs"
    on public.scan_feedback_logs for select
    using (auth.uid() = user_id);

