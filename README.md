# ISP Manager (IMS)

A Flutter app for a Pakistani internet provider. It keeps subscriber records with CNIC uploads, tracks monthly billing, sends reminders before bills are due, keeps a ledger of payments, and exports reports to PDF and Excel. The backend is Supabase.

## Setup

1. **Create the database:** in your Supabase project, open the SQL Editor, paste all of [`supabase/migrations/20261113000000_init.sql`](supabase/migrations/20261113000000_init.sql), and run it.
2. **Set up login (optional):** go to Supabase → Authentication → Providers → Email. If you'll create the owner account yourself, turn off "Confirm email".
3. **Add your keys:** copy `env.example.json` to `env.json` and fill in the values from Project Settings → API (the Project URL and the anon/publishable key). `env.json` is git-ignored, so the keys stay out of the repository.
4. **Run the app:**
   ```sh
   flutter pub get
   flutter run --dart-define-from-file=env.json
   ```
   Android builds also need `flutter doctor --android-licenses` run once.
5. **First steps in the app:** create an account, go to Settings and fill in your company details and packages, then tap ➕ to add your first user.

## How billing works
- **First bill:** when a user is added, the first bill is due one month after the connection date. The bill day stays the same each month; for example, a user connected on the 31st is billed on 28/29 Feb and 31 Mar.
- **Collecting a payment:** this records the payment and moves the user to the next billing date. Any unpaid amount, after discount, carries forward as a balance and is added to the next bill. The `collect_payment` function in Postgres does all of this in a single step.
- **Statuses:** 🟢 Active · 🟡 Due soon (within the reminder days) · 🔴 Expired (billing date passed) · ⚫ Suspended.

## Notifications
For the MVP, reminders are **scheduled on the device** (`flutter_local_notifications`) at 10:00 AM:
- one notification X days before the billing date and one on the due day
- each one lists the customer name, username and amount
- reminders for the same day are grouped into a single notification

The schedule is rebuilt every time the user list loads, so paid users drop off automatically.

**Planned upgrade:** server push using a Supabase cron job, an Edge Function and FCM. With that, reminders arrive even if the app hasn't been opened for weeks, and they can reach more than one device.

## Project layout
```
lib/
  core/        billing rules (pure + unit-tested), formatters, theme, config
  models/      Profile, Package, Subscriber, Payment
  data/        Repository – all Supabase calls
  services/    notifications, PDF/Excel export + receipts
  features/    auth, shell (bottom nav), dashboard, users, billing, ledger, settings
supabase/migrations/  database schema, RLS, storage policies, collect_payment()
```
