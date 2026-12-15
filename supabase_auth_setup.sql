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

alter table public.school_settings add column if not exists school_name text not null default 'Sunrise Primary School';
alter table public.school_settings add column if not exists teacher_invite_code text not null default 'LVL-TEACH-2026';
alter table public.school_settings add column if not exists updated_at timestamptz not null default now();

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

alter table public.classes add column if not exists section text not null default 'A';
alter table public.classes add column if not exists room text not null default 'Room 101';
alter table public.classes add column if not exists teacher_id uuid references auth.users(id) on delete set null;
alter table public.classes add column if not exists archived boolean not null default false;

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

alter table public.profiles add column if not exists class_id text references public.classes(id) on delete set null;
alter table public.profiles add column if not exists avatar text not null default '🦉';
alter table public.profiles add column if not exists subject text;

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
returns boolean language sql security definer stable set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

create or replace function public.is_teacher_or_admin()
returns boolean language sql security definer stable set search_path = public as $$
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
  -- Allow manual Admin account creation via Supabase Dashboard (empty metadata)
  -- so the Principal can be promoted via SQL without the trigger blocking auth.users insert.
  if req_role = '' then
    return new;
  end if;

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

-- ============================================================================
-- SECOND-PASS POLISH: Cross-Device Stars/Badges, Chapters Sync & School Name RPC
-- ============================================================================

-- Add persistent stars & badges to profiles
alter table public.profiles add column if not exists stars int not null default 20;
alter table public.profiles add column if not exists badges jsonb not null default '["🌱 New Explorer"]'::jsonb;

-- Safe RPC for students to earn stars/badges without modifying role or class_id
create or replace function public.award_student_stars(p_delta int, p_badge text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  cur_stars int;
  cur_badges jsonb;
begin
  if auth.uid() is null then
    return jsonb_build_object('ok', false);
  end if;
  select coalesce(stars, 20), coalesce(badges, '["🌱 New Explorer"]'::jsonb)
  into cur_stars, cur_badges
  from public.profiles where id = auth.uid();

  cur_stars := cur_stars + greatest(0, least(coalesce(p_delta, 0), 100));
  if p_badge is not null and p_badge <> '' and not (cur_badges ? p_badge) then
    cur_badges := cur_badges || to_jsonb(p_badge);
  end if;

  update public.profiles set stars = cur_stars, badges = cur_badges where id = auth.uid();
  return jsonb_build_object('ok', true, 'stars', cur_stars, 'badges', cur_badges);
end;
$$;

grant execute on function public.award_student_stars(int, text) to authenticated;

-- Public school name RPC (keeps teacher_invite_code Admin-only!)
create or replace function public.get_public_school_info()
returns jsonb language sql security definer stable set search_path = public as $$
  select jsonb_build_object('school_name', coalesce((select school_name from public.school_settings where id = 1), 'Sunrise Primary School'));
$$;

grant execute on function public.get_public_school_info() to anon, authenticated;

-- Chapters progress table (synced across devices)
create table if not exists public.chapters (
  id text primary key,
  grade int not null default 4,
  subject text not null default 'Math',
  title text not null,
  status text not null default 'Not Started',
  outcome text not null default 'NCERT',
  updated_at timestamptz not null default now()
);

alter table public.chapters enable row level security;
drop policy if exists "Authenticated read chapters" on public.chapters;
create policy "Authenticated read chapters" on public.chapters for select to authenticated using (true);
drop policy if exists "Teachers and admins manage chapters" on public.chapters;
create policy "Teachers and admins manage chapters" on public.chapters for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

do $$
begin
  alter publication supabase_realtime add table public.chapters;
exception when duplicate_object then null;
end $$;

-- ============================================================================
-- THIRD-PASS POLISH: Cascade Delete on Submissions + Weekly Plan & Resources Sync
-- ============================================================================

-- Ensure deleting an assignment automatically removes orphaned submissions
delete from public.assignment_submissions s
where not exists (select 1 from public.assignments a where a.id = s.assignment_id);

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'assignment_submissions_assignment_id_fkey'
  ) then
    alter table public.assignment_submissions
      add constraint assignment_submissions_assignment_id_fkey
      foreign key (assignment_id) references public.assignments(id) on delete cascade;
  end if;
end $$;

-- 13. Weekly Teaching Plan (Teacher -> Class Schedule)
create table if not exists public.weekly_plan (
  id text primary key,
  grade int not null default 4,
  date text not null default '2026-12-18',
  day text not null default 'Friday',
  subject text not null default 'Math',
  topic text not null,
  time text not null default '10:00 AM',
  created_at timestamptz not null default now()
);

alter table public.weekly_plan enable row level security;
drop policy if exists "Authenticated read weekly_plan" on public.weekly_plan;
create policy "Authenticated read weekly_plan" on public.weekly_plan for select to authenticated using (true);
drop policy if exists "Teachers and admins manage weekly_plan" on public.weekly_plan;
create policy "Teachers and admins manage weekly_plan" on public.weekly_plan for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

-- 14. Learning Resources (Teacher -> Student Fun Lessons)
create table if not exists public.resources (
  id text primary key,
  grade int not null default 4,
  subject text not null default 'Math',
  type text not null default 'Activity Guide',
  title text not null,
  summary text not null default '',
  created_at timestamptz not null default now()
);

alter table public.resources enable row level security;
drop policy if exists "Authenticated read resources" on public.resources;
create policy "Authenticated read resources" on public.resources for select to authenticated using (true);
drop policy if exists "Teachers and admins manage resources" on public.resources;
create policy "Teachers and admins manage resources" on public.resources for all
  using (public.is_teacher_or_admin()) with check (public.is_teacher_or_admin());

do $$
declare
  tbl text;
begin
  foreach tbl in array array['weekly_plan', 'resources'] loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', tbl);
    exception when duplicate_object then null;
    end;
  end loop;
end $$;

-- ============================================================================
-- FOURTH-PASS FIXES: Homework PDF/DOCX Attachments + Explicit Table Grants
-- ============================================================================

-- Allow teachers to attach a PDF or DOCX question sheet to any homework assignment
alter table public.assignments add column if not exists attachment_name text not null default '';
alter table public.assignments add column if not exists attachment_type text not null default '';
alter table public.assignments add column if not exists attachment_data text not null default '';

-- Ensure authenticated & anon roles have base schema/table privileges
-- (Row Level Security policies still strictly enforce per-role access!)
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant select on public.classes, public.school_settings to anon;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.is_teacher_or_admin() to authenticated;
alter default privileges in schema public grant select, insert, update, delete on tables to authenticated;

-- ============================================================================
-- FIFTH-PASS FIXES: Student Own-Attendance Read Policy + Admin Roster Delete
-- ============================================================================

-- Let students view their own attendance records (read-only)
drop policy if exists "Students read own attendance" on public.attendance;
create policy "Students read own attendance" on public.attendance for select
  to authenticated
  using (student_id = auth.uid()::text);

-- Allow Admins to remove non-admin profiles from the school roster
drop policy if exists "Admins delete non-admin profiles" on public.profiles;
create policy "Admins delete non-admin profiles" on public.profiles for delete
  to authenticated
  using (public.is_admin() and role <> 'admin');

-- ============================================================================
-- MULTI-SUBJECT STARTER QUESTIONS & HOMEWORK SEED (Math, EVS, English, Hindi)
-- ============================================================================

insert into public.questions (id, grade, subject, type, difficulty, marks, competency, prompt, options, answer, explanation) values
  ('q4m1', 4, 'Math', 'MCQ', 'Easy', 1, 'M401: Fractions', 'Which fraction is equivalent to half (1/2) of a chocolate bar divided into 8 equal pieces?', '["2/8","4/8","5/8","6/8"]'::jsonb, '4/8', 'Half of 8 equal pieces is 4 pieces, so 4/8 = 1/2.'),
  ('q4m2', 4, 'Math', 'MCQ', 'Medium', 1, 'M402: Perimeter & Area', 'A rectangular classroom rug is 7 m long and 4 m wide. What is its perimeter?', '["11 m","22 m","28 m","18 m"]'::jsonb, '22 m', 'Perimeter = 2 x (7 + 4) = 22 m.'),
  ('q4m3', 4, 'Math', 'Short Answer', 'Medium', 2, 'M403: Multi-digit Ops', 'A school library packed 24 storybooks into each of 15 boxes. How many storybooks were packed in total?', '[]'::jsonb, '360', '24 x 15 = 360 storybooks.'),
  ('q4v1', 4, 'EVS', 'MCQ', 'Easy', 1, 'EVS401: Water Cycle', 'In the water cycle, what is the process called when water vapour cools to form clouds?', '["Evaporation","Condensation","Filtration","Freezing"]'::jsonb, 'Condensation', 'Cooling water vapour turns into droplets during condensation.'),
  ('q4v2', 4, 'EVS', 'MCQ', 'Easy', 1, 'EVS402: Plants', 'Which part of a plant absorbs water and minerals from the soil?', '["Leaves","Roots","Flowers","Stem"]'::jsonb, 'Roots', 'Roots hold the plant firmly and absorb water and minerals from the soil.'),
  ('q4v3', 4, 'EVS', 'True/False', 'Easy', 1, 'EVS401: Water Cycle', 'True or False: Boiling water kills harmful germs and makes it safer to drink.', '["True","False"]'::jsonb, 'True', 'Boiling water for a few minutes kills disease-causing germs.'),
  ('q4e1', 4, 'English', 'MCQ', 'Easy', 1, 'E402: Tenses', 'Choose the correct past tense verb: "Yesterday, Aarav ____ a colorful kite in the park."', '["fly","flies","flew","flying"]'::jsonb, 'flew', '"Flew" is the simple past tense of "fly".'),
  ('q4e2', 4, 'English', 'MCQ', 'Easy', 1, 'E403: Pronouns', 'Fill in the blank: "Meera loves reading. ____ visits the library every Friday."', '["He","She","They","It"]'::jsonb, 'She', '"She" is the correct singular pronoun for Meera.'),
  ('q4e3', 4, 'English', 'MCQ', 'Medium', 1, 'E404: Vocabulary', 'Which word is the opposite (antonym) of "generous"?', '["Kind","Selfish","Happy","Brave"]'::jsonb, 'Selfish', '"Selfish" means the opposite of generous.'),
  ('q4h1', 4, 'Hindi', 'MCQ', 'Easy', 1, 'H401: विशेषण', '"बगीचे में सुंदर फूल खिले हैं।" इस वाक्य में विशेषण शब्द कौन-सा है?', '["बगीचे","सुंदर","फूल","खिले"]'::jsonb, 'सुंदर', '"सुंदर" फूल की विशेषता बताता है।'),
  ('q4h2', 4, 'Hindi', 'MCQ', 'Easy', 1, 'H402: विलोम शब्द', '"प्रकाश" शब्द का सही विलोम (उल्टा) शब्द क्या है?', '["उजाला","अंधकार","सूरज","चमक"]'::jsonb, 'अंधकार', 'प्रकाश का विलोम शब्द अंधकार होता है।'),
  ('q4h3', 4, 'Hindi', 'MCQ', 'Easy', 1, 'H403: वचन', '"तितली" शब्द का बहुवचन रूप क्या होगा?', '["तितलियाँ","तितलिये","तितलीयाँ","तितलों"]'::jsonb, 'तितलियाँ', 'ईकारांत स्त्रीलिंग शब्दों का बहुवचन "इयाँ" जोड़कर बनता है।'),
  ('q3m1', 3, 'Math', 'MCQ', 'Easy', 1, 'M301: Multiplication', '6 baskets with 8 mangoes each = how many mangoes?', '["42","48","54","36"]'::jsonb, '48', '6 x 8 = 48.'),
  ('q5m1', 5, 'Math', 'MCQ', 'Medium', 1, 'M501: Decimals', 'Convert 3/4 into a decimal.', '["0.25","0.50","0.75","0.80"]'::jsonb, '0.75', '3 / 4 = 0.75.')
on conflict (id) do nothing;

insert into public.assignments (id, class_id, subject, title, instructions, due_date, published, retry_policy, target_mode, question_ids) values
  ('asg_1', 'cls_4a', 'Math', 'Class 4 Math Checkpoint: Fractions & Perimeter', 'Read each question carefully! Up to 2 attempts allowed.', '2026-12-22', true, '2', 'class', '["q4m1","q4m2","q4m3"]'::jsonb),
  ('asg_2', 'cls_4a', 'EVS', 'EVS Explorer: Water Cycle & Plant Roots', 'Explore nature and answer all 3 EVS questions!', '2026-12-23', true, '2', 'class', '["q4v1","q4v2","q4v3"]'::jsonb),
  ('asg_3', 'cls_4a', 'English', 'English Grammar Quest: Tenses & Vocabulary', 'Choose the best word to complete each sentence.', '2026-12-24', true, '2', 'class', '["q4e1","q4e2","q4e3"]'::jsonb),
  ('asg_4', 'cls_4a', 'Hindi', 'हिन्दी अभ्यास: विशेषण, विलोम और वचन', 'प्रत्येक प्रश्न को ध्यान से पढ़ें और सही विकल्प चुनें।', '2026-12-25', true, '2', 'class', '["q4h1","q4h2","q4h3"]'::jsonb),
  ('asg_5', 'cls_3a', 'Math', 'Class 3 Math: Fun with Multiplication', 'Solve the mango basket multiplication problem!', '2026-12-24', true, '2', 'class', '["q3m1"]'::jsonb),
  ('asg_6', 'cls_5a', 'Math', 'Class 5 Math: Fractions to Decimals', 'Convert the fraction accurately into a decimal.', '2026-12-24', true, '2', 'class', '["q5m1"]'::jsonb)
on conflict (id) do nothing;

-- ============================================================================
-- CLASS 4A EXPANDED HOMEWORK & QUIZZES PACK (Math, EVS, English, Hindi)
-- ============================================================================

insert into public.questions (id, grade, subject, type, difficulty, marks, competency, prompt, options, answer, explanation) values
  ('q4m4', 4, 'Math', 'MCQ', 'Easy', 1, 'M404: Time & Clocks', 'A school assembly starts at 8:15 AM and lasts 35 minutes. What time does it finish?', '["8:40 AM","8:45 AM","8:50 AM","9:00 AM"]'::jsonb, '8:50 AM', '15 + 35 = 50 minutes, so the assembly ends at 8:50 AM.'),
  ('q4m5', 4, 'Math', 'MCQ', 'Easy', 1, 'M405: Money', 'Riya buys 3 notebooks at Rs. 25 each and gives a Rs. 100 note. How much change will she get back?', '["Rs. 15","Rs. 20","Rs. 25","Rs. 35"]'::jsonb, 'Rs. 25', '3 x 25 = Rs. 75, and 100 - 75 = Rs. 25 change.'),
  ('q4m6', 4, 'Math', 'MCQ', 'Medium', 1, 'M406: Division', 'If 96 crayons are shared equally among 8 art boxes, how many crayons go in each box?', '["10","11","12","14"]'::jsonb, '12', '96 / 8 = 12 crayons per box.'),
  ('q4m7', 4, 'Math', 'MCQ', 'Medium', 1, 'M402: Geometry', 'How many right angles does a square have?', '["2","3","4","6"]'::jsonb, '4', 'Every corner of a square forms a 90-degree right angle, making 4 right angles.'),
  ('q4v4', 4, 'EVS', 'MCQ', 'Easy', 1, 'EVS403: Nutrition', 'Which nutrient helps our body grow and repair muscles?', '["Proteins","Fats","Water","Salt"]'::jsonb, 'Proteins', 'Proteins (found in pulses, milk, eggs, and nuts) are body-building foods.'),
  ('q4v5', 4, 'EVS', 'MCQ', 'Easy', 1, 'EVS404: Animals', 'Which animal is known as the "Ship of the Desert" because it can store fat in its hump?', '["Horse","Camel","Elephant","Zebra"]'::jsonb, 'Camel', 'Camels are adapted to hot deserts and can travel long distances without water.'),
  ('q4v6', 4, 'EVS', 'MCQ', 'Easy', 1, 'EVS405: Solar System', 'Which planet is known as the Red Planet?', '["Venus","Mars","Jupiter","Saturn"]'::jsonb, 'Mars', 'Mars looks reddish because of iron oxide (rust) on its surface.'),
  ('q4v7', 4, 'EVS', 'True/False', 'Easy', 1, 'EVS406: Conservation', 'True or False: Turning off the tap while brushing your teeth helps save litres of clean water every day.', '["True","False"]'::jsonb, 'True', 'Closing the tap while brushing saves around 6 to 10 litres of water each time.'),
  ('q4e4', 4, 'English', 'MCQ', 'Easy', 1, 'E405: Adjectives', 'Identify the adjective in the sentence: "The playful puppy chased the red ball."', '["chased","puppy","playful","ball"]'::jsonb, 'playful', '"Playful" describes the noun "puppy", so it is an adjective.'),
  ('q4e5', 4, 'English', 'MCQ', 'Easy', 1, 'E406: Prepositions', 'Choose the correct preposition: "The owl is sitting ____ the branch of the mango tree."', '["on","into","between","under"]'::jsonb, 'on', 'We use "on" when something rests on top of a surface like a branch.'),
  ('q4e6', 4, 'English', 'MCQ', 'Easy', 1, 'E407: Plurals', 'What is the correct plural form of the word "leaf"?', '["leafs","leaves","leafes","leavs"]'::jsonb, 'leaves', 'Many nouns ending in -f change to -ves in the plural: leaf -> leaves.'),
  ('q4e7', 4, 'English', 'MCQ', 'Medium', 1, 'E408: Punctuation', 'Which sentence uses punctuation correctly?', '["where is my school bag.","Where is my school bag?","where is my school bag!","Where is my school bag,"]'::jsonb, 'Where is my school bag?', 'A question starts with a capital letter and ends with a question mark (?).'),
  ('q4h4', 4, 'Hindi', 'MCQ', 'Easy', 1, 'H404: पर्यायवाची', '"सूर्य" शब्द का सही पर्यायवाची शब्द कौन-सा है?', '["चाँद","रवि","बादल","नदी"]'::jsonb, 'रवि', 'सूर्य के पर्यायवाची रवि, दिनकर और भास्कर होते हैं।'),
  ('q4h5', 4, 'Hindi', 'MCQ', 'Easy', 1, 'H405: संज्ञा', '"हिमालय भारत का सबसे ऊँचा पर्वत है।" इस वाक्य में व्यक्तिवाचक संज्ञा कौन-सी है?', '["ऊँचा","पर्वत","हिमालय","सबसे"]'::jsonb, 'हिमालय', 'हिमालय एक विशेष पर्वत का नाम है, इसलिए यह व्यक्तिवाचक संज्ञा है।'),
  ('q4h6', 4, 'Hindi', 'MCQ', 'Easy', 1, 'H406: लिंग', '"शेर" शब्द का सही स्त्रीलिंग रूप क्या है?', '["शेरनी","शेरी","शेरिनी","शेरा"]'::jsonb, 'शेरनी', 'शेर का स्त्रीलिंग रूप शेरनी होता है।'),
  ('q4h7', 4, 'Hindi', 'MCQ', 'Medium', 1, 'H407: मुहावरे', '"आँखों का तारा" मुहावरे का सही अर्थ क्या है?', '["बहुत दूर होना","बहुत प्यारा होना","नींद आना","गुस्सा होना"]'::jsonb, 'बहुत प्यारा होना', '"आँखों का तारा" का अर्थ होता है — अत्यंत प्रिय या बहुत प्यारा होना।')
on conflict (id) do nothing;

insert into public.assignments (id, class_id, subject, title, instructions, due_date, published, retry_policy, target_mode, question_ids) values
  ('asg_7', 'cls_4a', 'Math', 'Math Speed Quiz: Time, Money & Division', 'Test your speed on clocks, money change, division, and shapes!', '2026-12-23', true, '2', 'class', '["q4m4","q4m5","q4m6","q4m7"]'::jsonb),
  ('asg_8', 'cls_4a', 'EVS', 'EVS Quiz: Healthy Food, Animals & Planet Earth', 'Answer all 4 exciting science & nature quiz questions!', '2026-12-24', true, '2', 'class', '["q4v4","q4v5","q4v6","q4v7"]'::jsonb),
  ('asg_9', 'cls_4a', 'English', 'English Quiz: Adjectives, Prepositions & Plurals', 'Read each sentence carefully and pick the right grammar rule.', '2026-12-25', true, '2', 'class', '["q4e4","q4e5","q4e6","q4e7"]'::jsonb),
  ('asg_10', 'cls_4a', 'Hindi', 'हिन्दी क्विज़: पर्यायवाची, संज्ञा, लिंग और मुहावरे', 'सभी 4 प्रश्नों को ध्यान से पढ़ें और सही उत्तर चुनें।', '2026-12-26', true, '2', 'class', '["q4h4","q4h5","q4h6","q4h7"]'::jsonb),
  ('asg_11', 'cls_4a', 'Math', 'Class 4A Weekend Math Challenge', 'Mix of fractions, time, division, and geometry practice!', '2026-12-27', true, 'unlimited', 'class', '["q4m1","q4m4","q4m6","q4m7"]'::jsonb),
  ('asg_12', 'cls_4a', 'EVS', 'Class 4A Nature & Environment Worksheet', 'Water cycle, plant roots, desert animals, and saving water.', '2026-12-28', true, 'unlimited', 'class', '["q4v1","q4v2","q4v5","q4v7"]'::jsonb)
on conflict (id) do nothing;
