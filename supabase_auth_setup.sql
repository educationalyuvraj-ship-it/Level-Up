-- ============================================================================
-- LevelUp Teacher Toolkit — Complete Supabase Cloud Auth + Real-Time Sync SQL
-- Run this entire script ONCE in Supabase Dashboard -> SQL Editor -> New Query
-- ============================================================================

-- 1. School settings (live rotating Teacher Invite Code)
create table if not exists public.school_settings (
  id int primary key default 1 check (id = 1),
  school_name text not null default 'Sunrise Primary School',
  teacher_invite_code text not null default 'LVL-TEACH-2026',
  updated_at timestamptz not null default now()
);

insert into public.school_settings (id, school_name, teacher_invite_code)
values (1, 'Sunrise Primary School', 'LVL-TEACH-2026')
on conflict (id) do nothing;

-- 2. Classes (live per-class Student Join Codes)
create table if not exists public.classes (
  id text primary key,
  name text not null,
  grade text not null,
  join_code text not null unique,
  teacher_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

insert into public.classes (id, name, grade, join_code) values
  ('cls_1a', 'Class 1A — Sprouts', 'Class 1', 'SPROUT-1A'),
  ('cls_2a', 'Class 2A — Butterflies', 'Class 2', 'BUTTERFLY-2A'),
  ('cls_3a', 'Class 3A — Stars', 'Class 3', 'STAR-3A'),
  ('cls_4a', 'Class 4A — Owls', 'Class 4', 'OWL-4A'),
  ('cls_5a', 'Class 5A — Rockets', 'Class 5', 'ROCKET-5A')
on conflict (id) do nothing;

-- 3. Profiles (role-locked; users CANNOT self-register as 'admin')
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  full_name text not null,
  role text not null check (role in ('admin', 'teacher', 'student')),
  class_id text references public.classes(id) on delete set null,
  created_at timestamptz not null default now()
);

-- 4. Homework Assignments (published by teachers, synced live to students)
create table if not exists public.assignments (
  id text primary key,
  class_id text not null,
  subject text not null default 'Math',
  title text not null,
  instructions text not null default '',
  due_date text not null default '2026-12-22',
  retry_policy text not null default 'once',
  question_ids jsonb not null default '[]'::jsonb,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

-- 5. Real-Time Student Homework Progress & Submissions
--    status: 'in_progress' (still doing it) | 'completed' (finished) | 'graded'
create table if not exists public.assignment_submissions (
  id uuid primary key default gen_random_uuid(),
  assignment_id text not null,
  student_id text not null,
  student_name text not null default 'Student',
  status text not null check (status in ('in_progress', 'completed', 'graded')),
  answered_count int not null default 0,
  total_questions int not null default 0,
  auto_score numeric not null default 0,
  final_score numeric not null default 0,
  max_score numeric not null default 0,
  answers jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  unique (assignment_id, student_id)
);

-- Enable Row Level Security
alter table public.school_settings enable row level security;
alter table public.classes enable row level security;
alter table public.profiles enable row level security;
alter table public.assignments enable row level security;
alter table public.assignment_submissions enable row level security;

-- Helper functions
create or replace function public.is_admin()
returns boolean
language sql
security definer
stable
as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

create or replace function public.is_teacher_or_admin()
returns boolean
language sql
security definer
stable
as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role in ('admin', 'teacher'));
$$;

-- Public RPC so the Sign-Up screen can verify Teacher Invite & Class Join Codes
-- without exposing the raw school_settings table to anonymous users
create or replace function public.verify_invite_code(p_role text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  clean_role text := lower(trim(coalesce(p_role, '')));
  clean_code text := upper(trim(coalesce(p_code, '')));
  valid_tch_code text;
  cls_row record;
begin
  if clean_role = 'teacher' then
    select upper(trim(teacher_invite_code)) into valid_tch_code
    from public.school_settings where id = 1;
    return jsonb_build_object('valid', (clean_code <> '' and clean_code = valid_tch_code));
  elsif clean_role = 'student' then
    select id, name into cls_row
    from public.classes
    where upper(trim(join_code)) = clean_code
    limit 1;
    if cls_row.id is not null then
      return jsonb_build_object('valid', true, 'class_id', cls_row.id, 'class_name', cls_row.name);
    else
      return jsonb_build_object('valid', false);
    end if;
  end if;
  return jsonb_build_object('valid', false);
end;
$$;

grant execute on function public.verify_invite_code(text, text) to anon, authenticated;

-- RLS Policies: profiles
drop policy if exists "Users read own profile or admin/teacher" on public.profiles;
create policy "Users read own profile or admin/teacher"
  on public.profiles for select
  using (auth.uid() = id or public.is_teacher_or_admin());

drop policy if exists "Only admins update profiles" on public.profiles;
create policy "Only admins update profiles"
  on public.profiles for update
  using (public.is_admin())
  with check (public.is_admin());

-- RLS Policies: school_settings
drop policy if exists "Admins manage school settings" on public.school_settings;
create policy "Admins manage school settings"
  on public.school_settings for all
  using (public.is_admin())
  with check (public.is_admin());

-- RLS Policies: classes
drop policy if exists "Authenticated read classes" on public.classes;
create policy "Authenticated read classes"
  on public.classes for select
  to authenticated
  using (true);

drop policy if exists "Teachers and admins manage classes" on public.classes;
create policy "Teachers and admins manage classes"
  on public.classes for all
  using (public.is_teacher_or_admin())
  with check (public.is_teacher_or_admin());

-- RLS Policies: assignments
drop policy if exists "Authenticated read assignments" on public.assignments;
create policy "Authenticated read assignments"
  on public.assignments for select
  to authenticated
  using (true);

drop policy if exists "Teachers and admins manage assignments" on public.assignments;
create policy "Teachers and admins manage assignments"
  on public.assignments for all
  using (public.is_teacher_or_admin())
  with check (public.is_teacher_or_admin());

-- RLS Policies: assignment_submissions (live progress)
drop policy if exists "Authenticated read submissions" on public.assignment_submissions;
create policy "Authenticated read submissions"
  on public.assignment_submissions for select
  to authenticated
  using (true);

drop policy if exists "Students upsert own progress and teachers update" on public.assignment_submissions;
create policy "Students upsert own progress and teachers update"
  on public.assignment_submissions for all
  to authenticated
  using (student_id = auth.uid()::text or public.is_teacher_or_admin())
  with check (student_id = auth.uid()::text or public.is_teacher_or_admin());

-- Server-side trigger: enforces Invite/Join Code on auth.users signup & blocks admin self-signup
create or replace function public.handle_new_levelup_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  req_role text := lower(coalesce(new.raw_user_meta_data->>'role', ''));
  req_code text := upper(trim(coalesce(new.raw_user_meta_data->>'invite_code', '')));
  req_name text := trim(coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)));
  valid_teacher_code text;
  matched_class_id text;
begin
  if req_role = 'admin' then
    raise exception 'Admin accounts cannot be created via public sign-up.';
  end if;

  if req_role = 'teacher' then
    select upper(trim(teacher_invite_code)) into valid_teacher_code
    from public.school_settings where id = 1;
    if req_code = '' or req_code <> valid_teacher_code then
      raise exception 'Invalid Teacher Invite Code.';
    end if;
    insert into public.profiles (id, email, full_name, role, class_id)
    values (new.id, new.email, req_name, 'teacher', null);
  elsif req_role = 'student' then
    select id into matched_class_id
    from public.classes
    where upper(trim(join_code)) = req_code
    limit 1;
    if matched_class_id is null then
      raise exception 'Invalid Class Join Code.';
    end if;
    insert into public.profiles (id, email, full_name, role, class_id)
    values (new.id, new.email, req_name, 'student', matched_class_id);
  else
    raise exception 'Role must be either teacher or student.';
  end if;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_levelup_user();

-- Enable Supabase Realtime broadcasts for live codes, homework, and student progress
do $$
begin
  alter publication supabase_realtime add table public.school_settings;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.classes;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.assignments;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.assignment_submissions;
exception when duplicate_object then null;
end $$;

-- ============================================================================
-- FINAL STEP: Promote your Principal / Admin account manually after creating
-- that user in Supabase Dashboard -> Authentication -> Users:
--
--   insert into public.profiles (id, email, full_name, role)
--   values ('<USER_UUID>', 'principal@school.edu', 'Principal Sharma', 'admin')
--   on conflict (id) do update set role = 'admin';
-- ============================================================================
