# Admin setup

How to create the first admin and sign in. The same steps work on dev and prod projects.
(`docs/deploy.md` covers the rest of the deployment.)

## How admin access works

- Anyone can have a Supabase **account**, but only users listed in the `admin_users` table are **admins**.
- The database function `is_admin()` checks that table. Row-level security uses it, so it is what actually protects the data.
- The app's `/admin/*` pages also check it and redirect everyone else (signed-out visitors go to the login page, non-admins go to the home page).
- There is no hard-coded admin id anywhere. Adding or removing a row in `admin_users` is the whole process.

## 1. Create the user

1. Supabase **Dashboard → Authentication → Users → Add user → Create new user**.
2. Enter the admin's email and a strong, unique password. Tick **Auto Confirm User**.
3. Copy the user's **UID** (a UUID) from the users list.

## 2. Make them an admin

Open **Dashboard → SQL Editor** and run, with your UUID:

```sql
insert into public.admin_users (user_id) values ('<user-uuid>');
```

Check it worked:

```sql
select u.email, a.created_at
from public.admin_users a join auth.users u on u.id = a.user_id;
```

This must be done in the SQL Editor (or with the service role). Nobody can add themselves from the app: the table is only writable by existing admins.

## 3. Turn on two-step verification (TOTP)

1. **Authentication → Sign In / Providers** (older dashboards: **Authentication → Settings**): make sure **TOTP (Authenticator App)** MFA is enabled for enrollment and verification.
2. Open the app at `/admin/login` and sign in.
3. First sign-in: you are sent to **Set up two-step verification**.
   - In an authenticator app (Google Authenticator, Authy, 1Password...) add an account using the **setup key** shown, or tap **Open in authenticator app** on a phone.
   - Enter the 6-digit code to confirm. You land on the admin dashboard.
4. Later sign-ins: after the password you are asked for a 6-digit code.

(A QR code is not shown yet, see task ADM-07.)

## 4. Disable public sign-ups

There is exactly one admin, so nobody else should be able to create accounts.
**Authentication → Sign In / Providers → Email:** turn **off** "Allow new users to sign up".
Do this before launch (see DEP-03). Users you create by hand in step 1 still work.

## Adding another admin later

Repeat steps 1 and 2 for the new person, then have them do step 3 on their first sign-in.

## Removing an admin

```sql
delete from public.admin_users where user_id = '<user-uuid>';
```

They lose all admin access immediately. Also delete or disable their user under Authentication → Users if they should not sign in at all.

## Lost phone / authenticator

An admin who lost their authenticator cannot sign in. Reset it from the dashboard:

1. **Authentication → Users →** open the user **→** remove their MFA factor (if your dashboard version has no button, use the SQL below).
2. SQL alternative:
   ```sql
   delete from auth.mfa_factors where user_id = '<user-uuid>';
   ```
3. They sign in again and set up a new authenticator (step 3).

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| "Incorrect email or password." | Wrong credentials, or the user was not auto-confirmed. Check the user in the dashboard. |
| Signs in but lands on the home page | The user is not in `admin_users` (step 2), or the `is_admin()` check failed. Run the check query above. |
| Stuck on the code page | Phone clock is off by more than ~30 seconds: enable automatic time on the phone. |
| Blank white page when opening the app | Missing `--dart-define` values (see `docs/deploy.md` step 8). The browser console shows the error. |

## Known limitation: two-step is enforced by the app only

The app requires the code before showing admin pages, but `is_admin()` does not check that the session passed the code step (the `aal2` level). Someone who has an admin's password could call the API directly without a code. To close this, `is_admin()` would have to require `auth.jwt() ->> 'aal' = 'aal2'`. That also blocks password-only scripts such as `scripts/concurrency_test.py`, so it is not enabled yet. Decide before launch.
