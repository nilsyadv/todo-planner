# Security review — TODO Planner

Role: senior security engineer. Scope: offline-first Flutter app + self-hosted AI/mail proxy (`server/`) + Android native. Method: attacker-model walkthrough of each trust boundary (remote proxy, local IPC, credential storage at rest, device backup). No destructive testing; findings are from source review.

**Overall:** solid baseline. Parameterised SQL throughout (no injection), constant-time hash compare, strong server input validation, `taskAffinity=""`, scoped `<queries>` (no `QUERY_ALL_PACKAGES`), secrets gitignored, Dart `--obfuscate`. Gaps below are ranked by real-world risk.

---

## 1. Weak password KDF — PBKDF2-HMAC-SHA256, 20,000 iterations  (High / defense-in-depth)

`lib/features/auth/data/email_auth.dart` — `iterations = 20000`.

**Attack:** local email accounts hash with 20k iterations. OWASP 2023 floor for PBKDF2-HMAC-SHA256 is **600,000**. The hash lives in Keystore-backed secure storage, but on a rooted/compromised device (or a Keystore-stripped off-device copy) the blob is extractable, and 20k iterations + an 8-char minimum with no complexity rule makes offline brute force of common passwords cheap (commodity GPU: billions of PBKDF2-20k guesses/sec range).

**Fix:** raise to ≥210,000 (ideally 600,000). `iterations` is already stored per-credential, so this is migration-safe: new sign-ups and password changes use the higher count; existing logins still verify against their stored count, and you can transparently re-hash on next successful login.

```dart
EmailAuthService(this._store, { ... this.iterations = 210000, ... });
```

Measure cold-device login latency after the change; 210k on a low-end phone is typically well under the single hash this flow does. Consider also a minimum of 10–12 chars or a breached-password check.

---

## 2. Open password-reset mail relay  (Medium)

`server/src/app.js` `resetMail` + `server/src/mail.js`.

**Attack:** `accessToken` defaults to `''` → `checkToken` is a no-op, so `/v1/mail/reset` is **unauthenticated** on a default deploy. The caller supplies both `email` (any recipient) and `tempPassword` (any `[A-Za-z0-9]{8,32}` string). The server emails a branded *"Your temporary password: X"* message to arbitrary addresses. The temp-password hash is generated and stored **on the victim's device**, so a stranger's email does not grant account access — but it is a **branded phishing / spam amplifier** that lends your domain's reputation to attacker-chosen content. Rate limits (3/address/hr, 10/IP/hr) blunt volume but a botnet spreads across IPs.

**Fix (any of, ideally all):**
- **Require `PROXY_ACCESS_TOKEN` in production** — fail closed. Make `server.js` refuse to start without it (or log a loud warning), and document it as mandatory.
- Keep the mail template fully server-owned (it already is) — good; don't ever let the body become caller-controlled.
- Tighten `resetMailPerAddress` and add a global/day cap.

```js
// server.js
const accessToken = env.PROXY_ACCESS_TOKEN ?? '';
if (!accessToken && env.NODE_ENV === 'production') {
  throw new Error('PROXY_ACCESS_TOKEN is required in production');
}
```

Note: the same empty-token default also leaves `/v1/plan` as an open LLM relay. That one is lower risk (the *caller* supplies their own provider key, so your keys aren't exposed and they pay the bill), but closing the token closes both.

---

## 3. App data in device backup — `allowBackup` defaults to true  (Medium)

`android/app/src/main/AndroidManifest.xml` sets neither `android:allowBackup` nor `dataExtractionRules`.

**Attack:** Android defaults `allowBackup="true"`. The Drift SQLite file (tasks, **notes, money, sleep/mood/health logs** — all personal, stored in plaintext in app-private storage) is eligible for Google auto-backup and, on devices/OS levels that still permit it, `adb backup`. flutter_secure_storage blobs are Keystore-encrypted, but the DB is not. Personal data can leave the device through a channel the app doesn't control.

**Fix:** you already ship your own Drive backup, so opt out of system backup:

```xml
<application android:allowBackup="false" ... >
```

If you'd rather keep cloud restore for non-sensitive prefs, instead add `android:dataExtractionRules="@xml/data_extraction_rules"` (and `fullBackupContent` for API ≤30) excluding the DB file and `flutter_secure_storage`.

---

## 4. Account lockout is in-memory only  (Medium, compounds #1)

`email_auth.dart` — `_failures` / `_lockedUntil` are instance maps. 5 tries / 30 s.

**Attack:** lockout state dies with the process. An attacker driving the login UI (or, more realistically, the underlying store) just restarts the app to reset the counter → effectively unlimited online guessing. And since the hash is local, a determined attacker bypasses this code entirely and brute-forces the extracted hash offline — which is why #1 is the real control. The in-memory throttle is close to cosmetic.

**Fix:** persist failure count + lockout-until per address (shared_preferences or the secure store), and escalate the backoff (e.g. exponential, capped). Don't rely on process memory for a security limit.

---

## 5. Saved "quick login" stores the reversible plaintext password  (Low–Medium)

`lib/features/auth/data/saved_login.dart` — `SavedLogin.password` is written as-is into secure storage so biometric unlock can replay the normal email login.

**Attack:** on a rooted device, dumping the Keystore-decrypted value yields the user's **actual password** (commonly reused on other services), not just a local token. Higher blast radius than a one-way hash.

**Fix:** don't persist the password. After the first successful login, mint a random high-entropy "device unlock" secret, store *that*, and verify it against a second stored hash — or gate the real login behind the biometric and never keep the password material. If replaying the exact password is unavoidable for your flow, document the tradeoff and at minimum require `StorageCipher`/strong-box and set `AndroidOptions(encryptedSharedPreferences: true)` explicitly.

---

## 6. Exported widget background receiver writes to the DB from any app's broadcast  (Low)

Manifest: `es.antonborri.home_widget.HomeWidgetBackgroundReceiver` is `exported="true"` with no signature permission; handler `lib/features/widget/data/widget_background.dart` → `handleWidgetComplete` runs `repo.setDone(id, done)` on an attacker-supplied `planner://widget/complete?id=…&to=…` URI.

**Attack:** a malicious app on the same device broadcasts that action and toggles a task's done-state (and triggers a reminder resync) in the active user's DB. **Mitigated** because task ids are random UUIDv4 and the attacker can't read the DB to learn them, so it can't target a specific task — impact is near nil in practice. It's a plugin-mandated export (the launcher must deliver the PendingIntent), so you can't simply un-export it.

**Fix (optional hardening):** have `widgetBackgroundCallback` ignore intents that didn't originate from your own PendingIntent where the plugin exposes that, or treat the callback as untrusted input (it already validates scheme/host/path and parses ids defensively — keep it that way). Low priority; note it and move on.

---

## 7. `debugPrint` runs in release → exception text to logcat  (Low)

46 `debugPrint(...)` calls; several log exception objects (`google_account_picker.dart`, `onedrive_gateway.dart`, auth stores). Flutter's `debugPrint` is **not** stripped in release — it reaches logcat, readable by anyone with `adb` or (pre-Android-10) other apps.

**Attack:** no password/key is printed directly, but exception messages can carry incidental context (addresses, token-exchange error bodies). Information disclosure.

**Fix:** wrap in `if (kDebugMode)` or route through a logger that no-ops in release:

```dart
if (kDebugMode) debugPrint('Could not save OneDrive tokens: $e');
```

---

## 8. Release build: no R8/Kotlin minify-obfuscate  (Nit)

`android/app/build.gradle.kts` sets no `isMinifyEnabled`/`isShrinkResources`. Dart is obfuscated (`--obfuscate`), but Kotlin/Java native (focus-blocking, widget, channels) ships readable. No direct vuln; marginally eases reverse engineering.

**Fix (optional):** enable R8 for the release buildType with a Flutter-safe `proguard-rules.pro`.

---

## What's already good (keep it)
- `server/`: every field validated and clamped, `timingSafeEqual` on the proxy token, model name regex-constrained (no SSRF via Gemini URL path), provider base URLs server-fixed, API keys never logged (`redact`), error messages scrubbed, request size + slow-client timeouts.
- App: Drift query builder / constant `customStatement` strings — no SQL injection. `_sameBytes` constant-time compare. `safeName` + UUID prefix on attachments — no path traversal. `taskAffinity=""`. Secrets gitignored, `dart_defines.json` / `key.properties` / `*.jks` excluded.

## Suggested fix order
1. #1 PBKDF2 iterations (biggest control, migration-safe).
2. #3 `allowBackup="false"` (one line, stops passive data leak).
3. #2 require proxy token in prod (one guard, closes the relay).
4. #4 persist lockout, #5 stop storing plaintext password.
5. #7 gate debugPrint; #6, #8 optional.
