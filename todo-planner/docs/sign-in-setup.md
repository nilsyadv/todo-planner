# Sign-in

The first screen has three ways in:

1. **Email and password** (Log in / Sign up). Needs no setup and no server:
   the account lives on this device, the password is kept only as a salted
   PBKDF2 hash in the Android Keystore, and 5 wrong tries lock it for 30 s.
   It does not follow you to another phone.
   **Forgot password?** emails a one-time temporary password (valid 30
   minutes). Logging in with it makes the app ask for a new password at once;
   the old password keeps working until then, so nobody can lock you out by
   starting a reset. Sending email needs the mail relay on the planner proxy
   (`server/README.md`, "Password-reset mail": `MAIL_API_KEY`, `MAIL_FROM`) and
   a build made with `--dart-define=PLANNER_PROXY_URL=https://...` (and
   `--dart-define=MAIL_RELAY_TOKEN=...` if the proxy uses an access token).
   **No server needed:** instead, put a Resend key in the build and the app
   sends the email itself: `MAIL_API_KEY=re_...` and `MAIL_FROM="App
   <no-reply@yourdomain.com>"` (or `onboarding@resend.dev`, which can only
   mail your own Resend address, for testing). Put the values in
   `dart_defines.json` (copy `dart_defines.example.json`, it is git-ignored)
   and build with `flutter build apk --release --dart-define-from-file=dart_defines.json`.
   Trade-off: a key inside an app can be unpacked by anyone who gets the APK,
   who could then send mail as you (Resend's free limit of 100 a day caps the
   damage; use a "sending access" key and revoke it if abused). The app itself
   sends at most 3 reset mails per address per hour. A server avoids this.
   Without any of it a release build says it cannot send email; a debug build shows
   the temporary password on screen so the flow can be tried.
2. **Google account** ("Continue with Google" / "Sign up with Google").
   - Default, no setup: Android's own account chooser lists the Google
     accounts on the phone; the chosen address becomes the user (and gets its
     own private data). It tells the app *which* account, it does not check a
     password, so anyone holding the unlocked phone can pick any listed
     account. No profile photo, birthday or Drive backup this way.
   - With a Google Cloud OAuth client (`docs/google-drive-setup.md`) build with
     `--dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>`: real Google
     sign-in with profile details and Drive backup.
3. **Guest** trial: nothing is saved between runs.

Microsoft sign-in exists in code but its button only shows in a build made
with `--dart-define=MS_CLIENT_ID=<Entra application id>` (redirect URI
`todoplanner://auth`).

## Where backups go
- Google account: Google Drive (hidden app folder).
- Microsoft account: OneDrive (`Apps/<app name>`).
- Email account and guest: a backup file you export yourself (Settings >
  Backup & restore), because there is no cloud account behind them.
- Every 2 hours the app backs up automatically to the connected cloud while it
  is open (when there is one).
