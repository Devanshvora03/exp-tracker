# Hearth

A private shared expense tracker for Keval, Devansh, and Dhruvi. Anyone can add an expense. The app records who added it and who paid, then shows monthly totals and category charts.

The interface is Flutter, so the same app runs on Android, iPhone, and the website. The backend is Supabase on the free tier: pick a name, enter the household password, Postgres with Row Level Security, and realtime updates. No OTP emails, no social login, no paid services, and no analytics.

If you run the app without Supabase keys, it starts in **demo mode** on this device. Choose Keval, Devansh, or Dhruvi and enter the household password.

## What you get

- Name dropdown + household password. Only Keval, Devansh, and Dhruvi can join. No codes are emailed.
- Dashboard with period totals, category pie and bar charts, and who paid what.
- Expense list with search and filters for category, payer, author, type, date, and amount.
- Add / edit / delete expenses, including one-time vs monthly recurring.
- One-tap generation of this month’s recurring bills.
- Monthly reports and CSV export.
- Website build, so the household can use Hearth without installing the APK.
- Light and dark themes, INR by default, optional receipt photo.
- Offline cache. Writes made while offline stay on the device and the app reloads from Supabase when the connection returns.

## Palette

| Role | Hex |
| --- | --- |
| Background | `#F4F8FB` |
| Surface | `#FFFFFF` |
| Green | `#1B8A6B` |
| Blue | `#2B6CB0` |
| Ink | `#1A2B32` |
| Secondary text | `#5B6B73` |

## Screens

1. Auth — choose Keval, Devansh, or Dhruvi, then enter the password
2. Home — totals, charts, who paid
3. Expenses — search, filters, edit
4. Add / edit expense
5. Recurring bills
6. Reports
7. Settings — names, currency, categories, theme

## Run locally

Install [Flutter](https://docs.flutter.dev/get-started/install) 3.24 or newer.

```bash
cd xp-track
flutter pub get
cp .env.example .env
```

Put the Supabase project URL, anon / publishable key, and household password values in `.env`. That file is gitignored.

```bash
./scripts/run.sh
```

Demo mode starts when `.env` is missing or the keys are empty. Android and iOS builds use the same values.

## Build a release APK

A phone APK has to be a release build, signed, and compiled with the Supabase keys. Debug `flutter run` is only for development.

This Mac needs Java 21 and the Android SDK. Fill in `.env`, then:

```bash
./scripts/build_apk.sh
```

The file lands at `build/app/outputs/flutter-apk/app-release.apk`. Copy it to each Android phone, allow installs from that source, and open it.

`android/key.properties` and `android/app/hearth-release.jks` stay on this machine and are gitignored. Keep them if you want later APKs to update the installed app instead of requiring an uninstall.

The iPhone still needs a Mac with full Xcode and an Apple developer account. This machine currently cannot produce an iOS build.

## Build the website

If a phone cannot install the APK, use the website:

```bash
./scripts/build_web.sh
```

The files land in `build/web`. Serve that folder, or run `./scripts/run.sh -d chrome` while developing.

## Create the Supabase project

1. Create a free project at [supabase.com](https://supabase.com).
2. Open **SQL Editor**, paste `supabase/schema.sql`, and run it.
3. Run `supabase/household_login.sql` after replacing `HOUSEHOLD_PASSWORD` with the padded password from `.env`. That creates Keval, Devansh, and Dhruvi. The app shows names only.
5. Open **Authentication → Providers → Email**:
   - Enable email.
   - Turn **off** “Confirm email” so a first login can create the account without sending mail.
6. Under **Authentication → URL Configuration**, you can leave the site URL as the default for a mobile app.
7. Copy **Project URL** and **anon public** key from **Project Settings → API**. The anon key is safe to ship in the client because Row Level Security limits every query to the household. Never put the service role key in the app.
8. Optional: **Storage** already gets a private `receipts` bucket from the schema. Receipt upload from the phone can be wired later; the form currently keeps a local photo path.

The schema creates one group, seeds categories, and installs a trigger on `auth.users`. If someone signs in with an email that is not on the allowlist, the trigger rejects the account. After the first successful PIN login, that person is added to the household automatically. Every signed-in phone then listens for ledger changes and also refreshes on a short timer, so the three allowed emails stay on the same data.

## Environment variables

Copy `.env.example` to `.env` and fill in:

| Name | Where it is used |
| --- | --- |
| `SUPABASE_URL` | `scripts/run.sh`, `scripts/build_apk.sh`, and `scripts/build_web.sh` |
| `SUPABASE_ANON_KEY` | Same scripts, passed as `--dart-define` |
| `HOUSEHOLD_PIN` | Same scripts, passed as `--dart-define` |
| `HOUSEHOLD_PASSWORD` | Same scripts, passed as `--dart-define` |

`.env` stays on this machine and is gitignored. Do not commit real keys. The release keystore files are gitignored as well.

## Database

| Table | Purpose |
| --- | --- |
| `allowed_emails` | The only three people who may sign in |
| `groups` | The single household and its currency |
| `profiles` | Display name and color for each member |
| `group_members` | Membership |
| `categories` | System categories, maintenance tags, and custom categories |
| `expenses` | Amount, category, date, type, added by, paid by |
| `expense_splits` | Custom split amounts |
| `recurring_templates` | Monthly bills |
| `settlements` | Payments that clear a balance |

RLS policies let a signed-in member read and write only their group. The allowlist itself is not readable from the client.

## Tests

```bash
flutter test \
  --dart-define=HOUSEHOLD_PIN="$HOUSEHOLD_PIN" \
  --dart-define=HOUSEHOLD_PASSWORD="$HOUSEHOLD_PASSWORD"
```

## Privacy

- No Google or Apple login.
- No analytics SDK.
- Data is visible only to the three household members.
- Demo mode never leaves the device.
