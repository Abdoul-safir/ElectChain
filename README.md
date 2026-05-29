# VotingSystem (ElectChain)

Cross-platform Flutter app for small-scale electronic elections, backed by **Supabase** (Postgres, Auth, RLS, Storage, Edge Functions).

## Features

- **Auth** — email/password sign-up and sign-in with optional email verification
- **Organizations** — multi-tenant workspaces; admins invite members by email or CSV (`name`, `email`)
- **Elections** — draft → open → closed lifecycle with scheduled voting windows
- **Candidates** — names, descriptions, optional photos
- **Voters** — per-election email invites, CSV bulk import, org-wide auto-eligibility when an election opens
- **Voting** — one ballot per voter, confirmation dialog, cryptographic receipt ID
- **Results** — live charts (optional hide-until-close), frozen final tally, PDF export
- **Reminders** — edge function emails non-voters (requires Resend configuration)

## Project structure

```
lib/
  main.dart              # Supabase init
  app.dart               # DI, router, theme
  blocs/auth/            # AuthBloc
  cubits/                # ElectionCubit, OrganizationCubit
  models/
  repositories/          # Supabase data access
  router/                # go_router routes
  screens/
  services/              # PDF generation
  theme/
  utils/
  widgets/
supabase/
  migrations/            # Schema, RLS, RPCs
  functions/send-reminder/
```

## Getting started

1. Create a [Supabase](https://supabase.com) project and apply migrations:

   ```bash
   supabase db push
   ```

2. Copy `env/example.json` values and run the app:

   ```bash
   flutter pub get
   flutter run \
     --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
     --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
   ```

3. (Optional) Deploy the reminder function and set secrets:

   ```bash
   supabase functions deploy send-reminder
   supabase secrets set RESEND_API_KEY=... REMINDER_FROM_EMAIL="VotingSystem <noreply@yourdomain.com>"
   ```

## License

MIT — see [LICENSE](LICENSE).
