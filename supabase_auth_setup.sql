-- ============================================================================
-- LevelUp Teacher Toolkit — Complete End-to-End Supabase Cloud Sync & Auth SQL
-- Run this ENTIRE script once in Supabase Dashboard -> SQL Editor -> New Query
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
  section text not null default 'A',
  room text not null default 'Room 101',
  join_code text not null unique,
  teacher_id uuid references auth.users(id) on delete set null,
  archived boolean not null default false,
  created_at timestamptz not null default now()
);

insert into public.classes (id, name, grade, section, room, join_code) values
  ('cls_1a', 'Class 1A — Sprouts', 'Class 1', 'A', 'Room 101', 'SPROUT-1A'),
  ('cls_2a', 'Class 2A — Butterflies', 'Class 2', 'A', 'Room 104', 'BUTTERFLY-2A'),
  ('cls_3a', 'Class 3A — Starlight', 'Class 3', 'A', 'Room 201', 'STAR-3A'),
  ('cls_4a', 'Class 4A — Wise Owls', 'Class 4', 'A', 'Room 204', 'OWL-4A'),
  ('cls_5a', 'Class 5A — Rockets', 'Class 5', 'A', 'Room 302', 'ROCKET-5A')
on conflict (id) do nothing;

-- 3. Profiles (role-locked; users CANNOT self-register as 'admin')
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  full_name text not null,
  role text not null check (role in ('admin', 'teacher', 'student')),
  class_id text references public.classes(id) on delete set null,
  avatar text not null default '🦉',
  subject text,
  created_at timestamptz not null default now()
);

-- 4. Custom & Bank Questions (synced so students on any device see teacher questions)
create table if not exists public.questions (
  id text primary key,
  grade int not null default 4,
  subject text not null default 'Math',
  type text not null default 'MCQ',
  difficulty text not null default 'Easy',
  marks numeric not null default 1,
  competency text not null default 'NCERT',
  prompt text not null,
  options jsonb not null default '[]'::jsonb,
  answer text not null,
  explanation text not null default '',
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

-- 5. Homework Assignments (embeds questions_snapshot for guaranteed cross-device rendering)
create table if not exists public.assignments (
  id text primary key,
  class_id text not null,
  subject text not null default 'Math',
  title text not null,
  instructions text not null default '',
  due_date text not null default '2026-12-22',
  published boolean not null default true,
  retry_policy text not null default '1',
  target_mode text not null default 'class',
  target_student_ids jsonb not null default '[]'::jsonb,
  question_ids jsonb not null default '[]'::jsonb,
  questions_snapshot jsonb not null default '[]'::jsonb,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.assignments add column if not exists published boolean not null default true;
alter table public.assignments add column if not exists target_mode text not null default 'class';
alter table public.assignments add column if not exists target_student_ids jsonb not null default '[]'::jsonb;
alter table public.assignments add column if not exists questions_snapshot jsonb not null default '[]'::jsonb;

-- 6. Real-Time Student Homework Progress & Graded Submissions
create table if not exists public.assignment_submissions (
  id uuid primary key default gen_random_uuid(),
  assignment_id text not null,
  student_id text not null,
  student_name text not null default 'Student',
  attempt int not null default 1,
  status text not null check (status in ('in_progress', 'completed', 'graded')),
  answered_count int not null default 0,
  total_questions int not null default 0,
  auto_score numeric not null default 0,
  final_score numeric not null default 0,
  max_score numeric not null default 0,
  answers jsonb not null default '{}'::jsonb,
  teacher_note text not null default '',
  updated_at timestamptz not null default now(),
  unique (assignment_id, student_id)
);

alter table public.assignment_submissions add column if not exists attempt int not null default 1;
alter table public.assignment_submissions add column if not exists teacher_note text not null default '';

-- 7. Admin <-> Teacher Faculty Tasks
create table if not exists public.admin_tasks (
  id text primary key,
  title text not null,
  assigned_to text not null,
  priority text not null default 'Medium',
  due_date text not null default '2026-12-24',
  status text not null default 'Pending',
  verified boolean not null default false,
  details text not null default '',
  teacher_note text not null default '',
  updated_at timestamptz not null default now()
);

-- 8. Teacher-Approved Student Recommendations / Tips
create table if not exists public.recommendations (
  id text primary key,
  student_id text not null,
  tier text not null default 'Enrichment',
  competency text not null default 'General',
  text text not null,
  status text not null default 'pending' check (status in ('pending', 'approved')),
  approved_by text not null default '',
  created_at timestamptz not null default now()
);

-- 9. Attendance Records
create table if not exists public.attendance (
  date_key text not null,
  class_id text not null,
  student_id text not null,
  status text not null check (status in ('Present', 'Absent', 'Late')),
  marked_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  primary key (date_key, student_id)
);

-- 10. Lessons (Teacher -> Student Fun Lessons)
create table if not exists public.lessons (
  id text primary key,
  grade int not null default 4,
  subject text not null default 'Math',
  title text not null,
  outcome text not null default 'NCERT',
  duration text not null default '30 mins',
  objective text not null default '',
  content text not null default '',
  created_at timestamptz not null default now()
);

-- 11. School Notices (Admin/Teacher -> Student Home)
create table if not exists public.notices (
  id text primary key,
  title text not null,
  date text not null default '2026-12-14',
  from_name text not null default 'School Office',
  body text not null default '',
  created_at timestamptz not null default now()
);

-- Enable Row Level Security on every table
alter table public.school_settings enable row level security;
alter table public.classes enable row level security;
alter table public.profiles enable row level security;
alter table public.questions enable row level security;
alter table public.assignments enable row level security;
alter table public.assignment_submissions enable row level security;
alter table public.admin_tasks enable row level security;
alter table public.recommendations enable row level security;
alter table public.attendance enable row level security;
alter table public.lessons enable row level security;
alter table public.notices enable row level security;

-- Role helpers
create or replace function public.is_admin()
returns boolean language sql security definer stable as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

create or replace function public.is_teacher_or_admin()
returns boolean language sql security definer stable as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role in ('admin', 'teacher'));
$$;

-- Public Invite / Join Code Verification RPC (callable before sign-up)
create or replace function public.verify_invite_code(p_role text, p_code text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  clean_role text := lower(trim(coalesce(p_role, '')));
  clean_code text := upper(trim(coalesce(p_code, '')));
  valid_tch_code text;
  cls_row record;
begin
  if clean_role = 'teacher' then
    select upper(trim(teacher_invite_code)) into valid_tch_code from public.school_settings where id = 1;
    return jsonb_build_object('valid', (clean_code <> '' and clean_code = valid_tch_code));
  elsif clean_role = 'student' then
    select id, name into cls_row from public.classes where upper(trim(join_code)) = clean_code and not archived limit 1;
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

-- RLS Policies
drop policy if exists "Users read own profile or admin/teacher" on public.profiles;
create policy "Users read own profile or admin/teacher" on public.profiles for select
  using (auth.uid() = id or public.is_teacher_or_admin());

drop policy if exists "Only admins update profiles" on public.profiles;
create policy "Only admins update profiles" on public.profiles for update
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins manage school settings" on public.school_settings;
create policy "Admins manage school settings" on public.school_settings for all
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Authenticated read classes" on public.classes;
create policy "Authenticated read classes" on public.classes for select to authenticated using (true);
drop policy if exists "Teachers and admins manage classes" on public.classes;
create policy "Teachers and admins manage classes" on public.classes for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

drop policy if exists "Authenticated read questions" on public.questions;
create policy "Authenticated read questions" on public.questions for select to authenticated using (true);
drop policy if exists "Teachers and admins manage questions" on public.questions;
create policy "Teachers and admins manage questions" on public.questions for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

drop policy if exists "Authenticated read assignments" on public.assignments;
create policy "Authenticated read assignments" on public.assignments for select to authenticated using (true);
drop policy if exists "Teachers and admins manage assignments" on public.assignments;
create policy "Teachers and admins manage assignments" on public.assignments for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

-- Strict privacy on assignment_submissions: students ONLY see their own work!
drop policy if exists "Authenticated read submissions" on public.assignment_submissions;
drop policy if exists "Students read own submissions and teachers read all" on public.assignment_submissions;
create policy "Students read own submissions and teachers read all" on public.assignment_submissions for select
  to authenticated
  using (student_id = auth.uid()::text or public.is_teacher_or_admin());

drop policy if exists "Students upsert own progress and teachers update" on public.assignment_submissions;
create policy "Students upsert own progress and teachers update" on public.assignment_submissions for all
  to authenticated
  using (student_id = auth.uid()::text or public.is_teacher_or_admin())
  with check (student_id = auth.uid()::text or public.is_teacher_or_admin());

drop policy if exists "Teachers and admins read tasks" on public.admin_tasks;
create policy "Teachers and admins read tasks" on public.admin_tasks for select
  to authenticated using (public.is_teacher_or_admin());
drop policy if exists "Teachers update own tasks and admins manage all" on public.admin_tasks;
create policy "Teachers update own tasks and admins manage all" on public.admin_tasks for all
  to authenticated
  using (public.is_admin() or assigned_to = auth.uid()::text)
  with check (public.is_admin() or assigned_to = auth.uid()::text);

drop policy if exists "Students read own approved recs and staff read all" on public.recommendations;
create policy "Students read own approved recs and staff read all" on public.recommendations for select
  to authenticated
  using ((student_id = auth.uid()::text and status = 'approved') or public.is_teacher_or_admin());
drop policy if exists "Teachers and admins manage recommendations" on public.recommendations;
create policy "Teachers and admins manage recommendations" on public.recommendations for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

drop policy if exists "Teachers and admins manage attendance" on public.attendance;
create policy "Teachers and admins manage attendance" on public.attendance for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

drop policy if exists "Authenticated read lessons" on public.lessons;
create policy "Authenticated read lessons" on public.lessons for select to authenticated using (true);
drop policy if exists "Teachers and admins manage lessons" on public.lessons;
create policy "Teachers and admins manage lessons" on public.lessons for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

drop policy if exists "Authenticated read notices" on public.notices;
create policy "Authenticated read notices" on public.notices for select to authenticated using (true);
drop policy if exists "Teachers and admins manage notices" on public.notices;
create policy "Teachers and admins manage notices" on public.notices for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

-- Server-side Sign-Up Trigger (validates invite/join codes & blocks admin self-signup)
create or replace function public.handle_new_levelup_user()
returns trigger language plpgsql security definer set search_path = public as $$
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
    select upper(trim(teacher_invite_code)) into valid_teacher_code from public.school_settings where id = 1;
    if req_code = '' or req_code <> valid_teacher_code then
      raise exception 'Invalid Teacher Invite Code.';
    end if;
    insert into public.profiles (id, email, full_name, role, class_id, avatar)
    values (new.id, new.email, req_name, 'teacher', null, '👩‍🏫');
  elsif req_role = 'student' then
    select id into matched_class_id from public.classes where upper(trim(join_code)) = req_code and not archived limit 1;
    if matched_class_id is null then
      raise exception 'Invalid Class Join Code.';
    end if;
    insert into public.profiles (id, email, full_name, role, class_id, avatar)
    values (new.id, new.email, req_name, 'student', matched_class_id, '🦊');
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

-- Enable Supabase Realtime on all live tables
do $$
declare
  tbl text;
begin
  foreach tbl in array array[
    'school_settings', 'classes', 'profiles', 'questions', 'assignments',
    'assignment_submissions', 'admin_tasks', 'recommendations', 'attendance',
    'lessons', 'notices'
  ] loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', tbl);
    exception when duplicate_object then null;
    end;
  end loop;
end $$;

-- ============================================================================
-- PROMOTE YOUR PRINCIPAL / ADMIN ACCOUNT (run after creating user in Auth):
--   insert into public.profiles (id, email, full_name, role, avatar)
--   values ('<USER_UUID>', 'principal@school.edu', 'Principal Sharma', 'admin', '👩‍💼')
--   on conflict (id) do update set role = 'admin';
-- ============================================================================
