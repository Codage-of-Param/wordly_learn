# Wordly Learn — Supabase Full-Stack Package

Connect your **Wordly Learn** app directly to **Supabase** (Auth + PostgreSQL + Row Level Security) with zero custom server required.

## 4-Step Setup

1. **Create a Supabase Project**
   - Go to [supabase.com](https://supabase.com) and create a new project.
   - *(Tip for instant testing)* In **Authentication → Providers → Email**, you can turn off **Confirm email** during development so users can sign up and immediately land on the Preference Cards screen.

2. **Create Tables & RLS Policies**
   - Open **SQL Editor → New Query** in Supabase.
   - Paste and run `supabase/schema.sql`.
   - This creates `profiles`, `words`, `user_stats`, `daily_progress`, `journal_entries`, an automatic `on_auth_user_created` trigger, and strict Row Level Security policies.

3. **Seed All 64 Trilingual Words**
   - Open a new SQL query in Supabase SQL Editor.
   - Paste and run `supabase/seed_words.sql`.

4. **Connect Your Frontend**
   - Copy `frontend/config.example.js` to `frontend/config.js`.
   - Paste your **Project URL** and **anon public key** from **Supabase → Project Settings → API**:
     ```js
     window.WORDLY_SUPABASE_CONFIG = {
       url: "https://YOUR_PROJECT_ID.supabase.co",
       anonKey: "YOUR_SUPABASE_ANON_KEY"
     };
     ```
   - Open `frontend/index.html` locally (e.g. `npx serve frontend` or VS Code Live Server) or deploy `frontend/` directly to Vercel, Netlify, or GitHub Pages.

## What Syncs with Supabase

- **Sign Up / Log In / Session Restore** → `supabase.auth`
- **Display Name, 2 Learning Languages & English Level** → `public.profiles`
- **64 Trilingual Words (EN / HI / GU + Examples + Levels)** → `public.words`
- **Played, Win Rate, Streaks & Guess Distribution** → `public.user_stats`
- **Daily Board Progress** → `public.daily_progress`
- **Learned Word Journal** → `public.journal_entries`
