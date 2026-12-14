# LevelUp Teacher Toolkit — Pre-Connected Supabase + GitHub APK

This package is pre-connected to your Supabase project (`https://uraaoylrvavacfuzfzqj.supabase.co`) with **Role-Locked Login**, **Invite/Join Code Sign Up**, and **Real-Time Homework Progress** (Finished / Still Doing / Not Started).

## 1. One-Time Supabase Database Setup (2 minutes)
1. Open your Supabase Dashboard → **SQL Editor → New Query**.
2. Paste the entire contents of `supabase_auth_setup.sql` and click **Run**.
3. Go to **Authentication → Providers → Email** and turn **OFF** "Confirm email" so teachers and students can sign up and enter immediately with their invite/join codes.
4. Create your Principal/Admin user in **Authentication → Users**, then run the 3-line `insert into public.profiles` SQL at the bottom of `supabase_auth_setup.sql` with that user's UUID.

## 2. Build Your Android APK on GitHub
```bash
git add .
git commit -m "Connect Supabase live auth and real-time homework progress"
git push origin main
```
Then open GitHub → **Actions** → **Build LevelUp Android APK** and download `LevelUp-Teacher-Toolkit-APK`.
