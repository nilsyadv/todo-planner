# TODO Planner — Application Security Audit

**Assessor role:** Senior Application Security Engineer / Security Architect / Ethical Hacker
**Method:** Manual source & configuration review (SAST-style), architecture/data-flow analysis, dependency scan (`npm audit`, `flutter pub outdated`), secret scan, threat-model walkthrough per trust boundary. Mapped to OWASP Top 10 (2021), OWASP API Security Top 10 (2023), OWASP MASVS.
**Scope:** Flutter mobile app (`lib/`), self-hosted Node AI/mail proxy (`server/`), Android native (`android/`). Supersedes the quick `SECURITY_REVIEW.md`.
**Date:** 2026-12-31.

> **Limitations (read before trusting this report):** static review only. No running-instance DAST, no on-device dynamic testing, no TLS-interception test of the live proxy, no Android build executed to confirm the manifest changes compile, no decompilation of a release APK. iOS not assessed (Android-first). Third-party SDK internals (Drift, flutter_secure_storage, google_sign_in, AppAuth) are trusted as-is. Findings are evidence-based from code; where exploitability depends on conditions not verifiable from source, that is stated.

---

## 1. Executive Summary

The application is a **local-first personal planner**: almost all data and logic live on-device. There is no multi-user server holding user data, no server-side session, no payment rail, and no public web frontend. This architecture removes whole classes of risk (server-side BOLA/IDOR, mass assignment, stored XSS, SQLi against a shared DB) by construction. The one network service — a self-hosted proxy for the optional AI planner and password-reset email — is small, well-validated, and stateless.

Overall security hygiene is **above average for an indie app**: parameterised DB access (no injection), constant-time credential comparison, strong server-side input validation and clamping, no SSRF in the proxy, no secrets committed to source control, Dart release obfuscation, and sensible Android hardening (`taskAffinity=""`, scoped `<queries>`, notification-listener bound by system permission).

During this engagement **three findings were already remediated** (see V1–V3, status *Remediated this session*): PBKDF2 work factor raised 20k→210k, Android system backup disabled, and the proxy now fails closed in production without an access token.

**Remaining risk is concentrated in two themes:** (a) on-device credential/data protection against a *local attacker with the unlocked or rooted device* (weak points: reversible saved password, non-persistent lockout, data remanence after sign-out), and (b) local IPC / identity-assertion hardening. No CRITICAL or confirmed HIGH remote-exploitation vulnerability was found.

**Production readiness:** The **proxy service is production-ready** once deployed with its access token (now enforced) behind TLS. The **mobile app is suitable for production for the single-owner-device use case**, with the residual LOW/MEDIUM items below recommended before shipping to users who may share devices or face targeted local attackers. This report does **not** declare the application secure.

---

## 2. Application Architecture Overview

| Layer | Technology | Notes |
|---|---|---|
| Client | Flutter (Dart), Material 3, Riverpod, go_router | Android-first; iOS-ready, not assessed |
| Local DB | Drift (SQLite), schema v9, soft-delete | Per-tenant plaintext DB file in app-private storage |
| Local secrets | flutter_secure_storage (Android Keystore) | Email cred hashes, saved login, OAuth tokens |
| Auth | On-device email+password (PBKDF2), Google (SDK or device account picker), Microsoft (AppAuth, build-gated), guest | No server-side identity store |
| Network svc | `server/` Node ≥20, single dep `@anthropic-ai/sdk`, raw `node:http` | `/v1/plan` (AI), `/v1/mail/reset` (temp-password email), `/healthz` |
| 3rd-party | Google Drive (appDataFolder backup), OneDrive (build-gated), AI providers (BYO key), Resend-compatible mail API, date.nager.at (holidays) | |
| Native | Kotlin: home widgets, focus-blocking foreground service + overlay, notification listener | |

**Trust boundaries:** (1) app ↔ proxy (HTTPS, caller supplies own AI key + optional proxy token); (2) app ↔ Keystore (at-rest); (3) app ↔ other on-device apps (exported receivers / deep-link URIs); (4) app ↔ OS account & device-lock; (5) proxy ↔ AI/mail providers.

**Sensitive data:** tasks, notes, money ledger, sleep/mood/health logs, profile (name, email, DOB, gender, photo), email-account password hashes, saved plaintext password, OAuth tokens. All on-device; only AI-goal text + category names + timezone leave the device (to the user's own proxy → their own AI provider) after an explicit consent dialog.

---

## 3. Security Assessment Scope

**In scope & reviewed:** all `server/src/*.js`; auth (`email_auth.dart`, `saved_login.dart`, `auth_gateway.dart`, `auth_providers.dart`, `app_lock.dart`); backup/restore + attachments file handling; widget background IPC; Drift queries & migrations; Android manifest + Dockerfile; dependency manifests.
**Out of scope / not performed:** running DAST, APK decompilation, live TLS test, iOS, physical-device forensics, load/DoS testing against a live proxy, formal pentest of the AI providers.

---

## 4. Authentication & Authorization Review

- **Password storage:** PBKDF2-HMAC-SHA256, per-credential salt (16 B, `Random.secure`), **now 210,000 iterations** (V1). Constant-time compare (`_sameBytes`). Hash never leaves Keystore. **Good**, post-fix.
- **Password policy:** 8-char minimum, no complexity/breach check. **Weak-ish** (see V1 remediation note).
- **Brute-force throttle:** 5 tries / 30 s, but **in-memory only → resets on restart** (V4).
- **Saved "quick login":** stores the **reversible plaintext password** in Keystore to replay email login after biometric (V5).
- **Google sign-in (no-Cloud-client build):** the device account picker returns an email **with no credential check** — identity asserted, not authenticated (V6).
- **Microsoft idToken:** claims **decoded without signature/issuer/audience/expiry verification**; the `email` claim selects the tenant DB (V7). Build-gated behind `MS_CLIENT_ID`.
- **Session model:** no server session/JWT of the app's own. The authz boundary is the OS **device lock** via `AppLockGate` (30 s background grace). Reasonable for a local app.
- **Logout:** clears in-memory account state + provider session, but **does not wipe local DBs or the saved login** → data remanence (V8).
- **Authorization / IDOR / BOLA / privilege escalation:** **N/A at the data layer** — single-tenant-per-device, every query is scoped to the active tenant's own DB file; there is no server object store to reference across users. No roles/RBAC needed.

---

## 5. API Security Review (proxy `server/`)

Mapped to OWASP API Top 10:
- **API1 BOLA / API5 BFLA:** N/A — the proxy holds no user objects; it transforms a goal→plan and relays one email template. No object IDs.
- **API2 Broken Auth:** proxy token **now enforced in production** (V2). TLS termination assumed at the deploy layer.
- **API3 Excessive Data Exposure / API6 Mass Assignment:** request is explicitly allow-listed field-by-field (`parsePlanRequest`), output re-validated and clamped (`sanitizePlan`) — the model's response is never trusted. **Strong.**
- **API4 Resource exhaustion / rate limiting:** per-IP sliding window (30/10 min on `/v1/plan`; 10/IP + 3/address/hr on reset mail), 16 KiB body cap, 2 KiB reset body, upstream timeouts, slow-client `headersTimeout`/`requestTimeout`. **Good** — caveat: limiter is in-memory/per-instance (won't survive horizontal scaling; deployment note).
- **API7 Security misconfiguration:** `x-content-type-options: nosniff`, `cache-control: no-store` set; no CORS `Access-Control-Allow-Origin` header → not callable from browsers (correct for a mobile client; not a gap). No `Server` banner leakage beyond Node default.
- **API8 Injection:** no SSRF — provider base URLs are server-config constants, model name regex-constrained and `encodeURIComponent`'d (no path traversal into the Gemini URL). No SQLi (proxy has no DB).
- **API9 Improper inventory:** three endpoints, all documented in `server/README.md`.
- **API10 Insecure error responses:** errors scrubbed of keys (`redact`), class-only logging for unexpected errors, stable error codes. **Good.**

---

## 6. Database Security Review

- **SQL/NoSQL injection:** **None found.** Drift query builder (parameterised) everywhere; the only `customSelect`/`customStatement` use **constant** strings (`'SELECT 1'`, `'UPDATE day_logs SET water_goal = 12 WHERE water_goal = 8'`, `PRAGMA`). No user input concatenated into SQL.
- **At-rest encryption:** the **SQLite DB is plaintext** in app-private storage. On a non-rooted device, app sandboxing protects it; on root/backup it is readable. Mitigated for backup by V3 (allowBackup=false). SQLCipher is not used (see Recommendations).
- **Credentials:** no hardcoded DB credentials (SQLite is a local file). No DB network connection.
- **Transactions:** multi-row writes (completion, recurrence exceptions, restore) are wrapped in `_db.transaction()`; restore writes a safety copy first and rolls back on failure. **Good.**
- **Logs:** no SQL or row content logged; `debugPrint` logs exception objects only (V9).

---

## 7. Data Protection Review

- **In transit:** HTTPS to proxy/Drive/providers (release disallows cleartext by Android default; cleartext is **debug-manifest only**, LAN dev). No certificate pinning (acceptable — proxy URL is user-configurable BYO).
- **At rest:** Keystore for secrets (good) but **plaintext for the main DB** (see §6, V3).
- **Hashing:** PBKDF2 210k (V1). Temp reset password: 10-char from a 55-symbol alphabet via `Random.secure` (~57 bits), 30-min expiry, single-use, own salt/hash. **Good.**
- **Secret management:** `dart_defines.json`, `android/key.properties`, `*.jks`, `/release/` all gitignored; only `dart_defines.example.json` (template) tracked. Server secrets via env vars, never logged (`redact`). **Good.**
- **PII:** profile DOB/gender/photo kept on-device; only minimal AI-goal data egresses after consent. `redact()` scrubs keys from upstream errors.
- **Deletion/retention:** soft-delete + Undo; "Recently deleted" removed (rows persist in DB/backups until overwritten). No explicit retention/secure-wipe policy; sign-out leaves data (V8).

---

## 8. Infrastructure & Configuration Security Review

- **Docker:** `node:22-alpine`, `NODE_ENV=production`, `npm ci --omit=dev`, **non-root `USER node`**, minimal copy (src only), healthcheck. **Good.** Pin a digest and add `--ignore-scripts` for extra supply-chain safety (Recommendation).
- **Debug in prod:** cleartext + extra logging are debug-flavor only; proxy prod guard added (V2). Debug reset-password-on-screen is `kDebugMode`-gated.
- **Default credentials:** none.
- **Open ports:** proxy 8787 only; bind behind a reverse proxy/TLS.
- **HTTP security headers:** proxy sets `nosniff`/`no-store`; it serves JSON only (no HTML app) so CSP/HSTS are the TLS-terminating proxy's job — document that.
- **CI/CD:** **no pipeline present** (`.github/` absent) → no automated SAST/secret/dependency scanning gate (V12/INFO).
- **Secrets in VCS:** none found.

---

## 9. Dependency & Supply-Chain Review

- **Server:** `npm audit --omit=dev` → **0 vulnerabilities.** Single runtime dep (`@anthropic-ai/sdk ^1.13.0`) — small attack surface.
- **Flutter:** `flutter pub outdated` shows **~20 packages a minor version behind** (drift 2.35→2.36, go_router 18.1→18.2, file_picker 13.4→13.6, flutter_appauth 13.0→13.3, local_auth 3.0.2→3.0.4, material_ui 1.11→1.14, etc.). **No CVE/known-vulnerable package flagged**; these are routine updates. Keep current (V11/LOW).
- **Dependency confusion:** low risk — public pub.dev/npm packages, no private-scope shadowing seen.
- **Recommendation:** add `npm audit` + `flutter pub outdated`/OSV scanning + secret scanning to CI.

---

## 10. Business Logic Security Review

- **Payment / transaction manipulation:** **N/A** — the "money" feature is a **local personal ledger** (cents as ints in SQLite). No real funds move, no server, no charging. "Duplicate transaction", "payment manipulation" do not apply.
- **Race conditions:** writes are single-device, single-tenant, and wrapped in DB transactions; occurrence completion is idempotent on `(taskId, occurrence-millis)`. Low risk. The widget background engine and foreground app share one DB with `shareAcrossIsolates: true` (consistency handled by SQLite).
- **Workflow/auth bypass:** password-reset flow is one-time + expiring + forces a new password (`resetPending`); temp password is device-generated and server only relays it. "Forgot password" reveals nothing (same response regardless of account existence). **Good.**
- **Ownership validation:** inherent — only the active tenant's own DB is open.
- **Abuse of functionality:** the reset-mail endpoint is the one externally abusable workflow (V2, now gated).

---

## 11. Detailed Vulnerability Register

> Severity scale: CRITICAL / HIGH / MEDIUM / LOW / INFO. Status reflects changes made during this engagement.

### V1 — Weak password KDF work factor — **HIGH** → *Remediated this session*
- **Component/location:** `lib/features/auth/data/email_auth.dart` (`iterations`).
- **Explanation:** PBKDF2-HMAC-SHA256 ran at 20,000 iterations; OWASP 2023 floor is 600,000. With an 8-char minimum and no complexity rule, an attacker who extracts the Keystore blob (root/forensic) brute-forces common passwords cheaply offline.
- **Attack scenario:** rooted/stolen device → dump secure-storage → offline GPU cracking of the hash → account/password (often reused elsewhere).
- **Business impact:** credential compromise, password reuse pivot.
- **PoC (safe):** benchmark PBKDF2-20k vs 210k on target hardware; the former yields orders-of-magnitude more guesses/sec.
- **Remediation (applied):** default raised to **210,000** (per-credential `iterations` makes it migration-safe; old hashes still verify, new ones use the higher count). **Residual:** existing accounts keep 20k until re-hashed — add transparent re-hash on next successful login; consider 600k and a 10–12 char minimum / breached-password check.
- **Secure example:**
  ```dart
  EmailAuthService(this._store, { this.iterations = 210000, ... });
  // on successful login, if cred.iterations < iterations: re-hash with current password.
  ```

### V2 — Proxy open by default (mail/LLM relay) — **MEDIUM** → *Remediated this session (prod)*
- **Component/location:** `server/src/app.js` (`accessToken: ''`), `server/src/server.js`, `server/src/mail.js`.
- **Explanation:** with no `PROXY_ACCESS_TOKEN`, `checkToken` is a no-op; `/v1/mail/reset` accepts a caller-chosen recipient + temp-password string and emails a branded message; `/v1/plan` is an open relay (caller's own key).
- **Attack scenario:** attacker scripts branded "Your temporary password: X" emails to arbitrary inboxes → phishing/spam using the operator's domain reputation. (No account takeover: the hash lives on the victim's device.)
- **Business impact:** domain reputation damage, spam blacklisting, abuse costs.
- **Remediation (applied):** `server.js` now **exits in `NODE_ENV=production` when the token is unset** (verified: emits fatal and exits 1). **Residual:** dev default still open by design; tighten per-address cap and add a daily global cap for defence in depth.

### V3 — Personal DB exposed to device backup — **MEDIUM** → *Remediated this session*
- **Component/location:** `android/app/src/main/AndroidManifest.xml`; new `res/xml/data_extraction_rules.xml`.
- **Explanation:** `allowBackup` defaulted to true; the plaintext DB (notes, money, health logs) was eligible for cloud auto-backup / `adb backup` / device transfer.
- **Attack scenario:** `adb backup` on a debuggable/older device, or restore of the Google auto-backup elsewhere, exfiltrates personal data.
- **Remediation (applied):** `allowBackup="false"`, `fullBackupContent="false"`, and `dataExtractionRules` excluding all domains for both cloud-backup and device-transfer. **Residual:** **not yet build-verified** — run a release Gradle build to confirm the manifest/resource compile.

### V4 — Account lockout is non-persistent — **MEDIUM** (open)
- **Location:** `email_auth.dart` (`_failures`, `_lockedUntil` instance maps).
- **Explanation/attack:** lockout state dies with the process; an attacker restarts the app to reset the 5-try counter → effectively unlimited online guessing. (Offline cracking bypasses it entirely — V1 is the real control.)
- **Impact:** weakens brute-force resistance, compounds V1.
- **Remediation:** persist failure count + lock-until per address (secure store/prefs); exponential, capped backoff.

### V5 — Reversible plaintext password in secure storage — **MEDIUM** (open)
- **Location:** `lib/features/auth/data/saved_login.dart` (`SavedLogin.password`).
- **Explanation/attack:** quick-unlock stores the actual password so it can replay login; a Keystore dump on a rooted device yields the real (often reused) password, not just a one-way hash.
- **Impact:** higher blast radius than a hash (credential reuse).
- **Remediation:** store a random device-unlock secret verified against a second hash instead of the password; gate the real login behind biometric without persisting password material; set `AndroidOptions(encryptedSharedPreferences: true)` / StrongBox explicitly.

### V6 — Google (no-Cloud-client) sign-in asserts identity without authentication — **MEDIUM** (open, partly by design)
- **Location:** `auth_gateway.dart` `_google()` → `_picker.pick()` → `_googleFromDevice()`.
- **Explanation/attack:** when the build has no Google Cloud client, sign-in just **picks an email from the device account list with no credential check**; that email becomes the tenant key (which DB opens). Anyone holding the unlocked device can switch into any device-account's planner data.
- **Impact:** on a shared/unlocked device, one person reads another's data. The real boundary is the OS device lock + `AppLockGate`.
- **Remediation:** prefer the real Google SDK flow (verified token) in shipping builds; where the device picker is used, require the `AppLockGate`/biometric before exposing data and make the trust model explicit in docs.

### V7 — Unverified JWT drives tenant selection (Microsoft) — **LOW** (open, build-gated)
- **Location:** `auth_gateway.dart` `decodeJwtClaims` + `_microsoft()`.
- **Explanation:** the idToken is base64-decoded without signature/issuer/audience/expiry checks; its `email` claim selects the tenant DB. The token comes from the AppAuth code exchange over TLS (PKCE), so forgery needs TLS compromise — hence LOW — but an identity/authorization decision on an unverified token is an anti-pattern. Ships only when built with `MS_CLIENT_ID`.
- **Remediation:** validate the idToken (JWKS signature, `iss`, `aud`, `exp`) before using any claim for identity; or derive identity from the verified `/me` Graph call, not the raw token.

### V8 — Sign-out does not clear local data or saved credentials — **LOW** (open)
- **Location:** `auth_providers.dart` `signOut()`.
- **Explanation/attack:** sign-out saves a null account and clears the provider session but leaves the per-tenant DB, the saved plaintext login, and OAuth tokens on the device; the next person gets quick-unlock/biometric back into the prior account.
- **Impact:** data remanence on shared devices (compounds V5/V6).
- **Remediation:** offer an explicit "Sign out and remove this account's data from this device" that clears the tenant DB, saved login and tokens; at minimum clear the saved login on sign-out unless the user opted into quick-unlock.

### V9 — Exported widget background receiver writes to the DB — **LOW** (open)
- **Location:** `AndroidManifest.xml` `HomeWidgetBackgroundReceiver` (`exported="true"`); `lib/features/widget/data/widget_background.dart` / `widget_actions.dart`.
- **Explanation/attack:** any app can broadcast `es.antonborri.home_widget.action.BACKGROUND` with `planner://widget/complete?id=…&to=…` and toggle a task's done-state + trigger reminder resync. **Mitigated** — task IDs are random UUIDv4 the attacker cannot read, so targeting a specific task is infeasible; the export is plugin-mandated. The handler already validates scheme/host/path and parses defensively.
- **Remediation:** keep treating the URI as untrusted; where the plugin allows, verify the broadcast originated from the app's own PendingIntent. Low priority.

### V10 — `debugPrint` executes in release builds — **LOW** (open)
- **Location:** 46 call sites (e.g. `google_account_picker.dart`, `onedrive_gateway.dart`, auth stores).
- **Explanation:** Flutter's `debugPrint` is not stripped in release → exception text reaches logcat (readable via `adb`, and by other apps pre-Android-10). No password/key printed directly, but incidental context (addresses, token-exchange error bodies) can leak.
- **Remediation:** gate with `if (kDebugMode)` or a logger that no-ops in release.

### V11 — Outdated (non-vulnerable) dependencies — **LOW/INFO** (open)
- **Evidence:** `npm audit` 0 vulns; `flutter pub outdated` ~20 minor-behind, no CVE flagged.
- **Remediation:** schedule routine `pub upgrade`/`npm update`; add OSV/dep scanning to CI.

### V12 — No CI/CD security gate — **INFO** (open)
- **Evidence:** no `.github/` pipeline.
- **Remediation:** add CI running `flutter analyze`, `flutter test`, `npm audit`, `npm test`, secret scanning (gitleaks), and dependency scanning on every PR; build a release APK to catch manifest regressions (would have caught V3's build-verification gap).

### V13 — No R8/native code shrinking-obfuscation — **INFO** (open)
- **Evidence:** `build.gradle.kts` sets no `isMinifyEnabled`. Dart is `--obfuscate`'d; Kotlin/Java ships readable.
- **Remediation (optional):** enable R8 for release with a Flutter-safe `proguard-rules.pro`.

---

## 12. Risk Assessment

| Risk theme | Likelihood | Impact | Residual rating |
|---|---|---|---|
| Local attacker, rooted/stolen device (V1 residual, V4, V5, V6, V8) | Medium (needs device access) | High (personal data, reused password) | **MEDIUM** |
| Remote abuse of proxy (V2) | Low post-fix (prod token enforced) | Medium (reputation/spam) | **LOW** |
| Passive data leak via backup (V3) | Low post-fix | Medium | **LOW** (pending build-verify) |
| Local IPC tampering (V9) | Very low (random IDs) | Low | **LOW** |
| Info disclosure via logs (V10) | Low | Low | **LOW** |
| Supply chain (V11) | Low | Low–Medium | **LOW** |

No CRITICAL. No confirmed HIGH remains after V1–V3 remediation (V1 residual is the re-hash of legacy accounts).

---

## 13. Remediation Roadmap

**Done this session:** V1 (210k), V2 (prod token guard), V3 (backup opt-out).
**Before user-facing release (shared-device / targeted-local threat model):**
1. V3 — run a release Gradle build to verify manifest/resource compile.
2. V1 residual — transparent re-hash of legacy 20k accounts on login; raise minimum length.
3. V4 — persist lockout + exponential backoff.
4. V5 — stop storing the plaintext password.
5. V8 — add "sign out and wipe this account's local data".
**Next:**
6. V6 — require biometric/device-lock gate before data exposure in device-picker builds; prefer verified Google SDK flow.
7. V7 — verify the Microsoft idToken before using claims (if shipping MS).
8. V10 — gate `debugPrint`.
**Hygiene:**
9. V12 — CI with analyze/test/audit/secret-scan + release build.
10. V11/V13 — dependency updates; optional R8; Docker digest pin + `--ignore-scripts`.

---

## 14. Security Recommendations (hardening beyond the register)

- **Encrypt the DB at rest** (SQLCipher via `sqlcipher_flutter_libs`/`drift` encryption) with a Keystore-held key — closes the plaintext-DB exposure that underlies several local-attacker findings.
- **Distributed rate limiting** (Redis) if the proxy is ever scaled past one instance.
- **TLS/HSTS** enforced at the proxy's terminator; document that the Node service must sit behind it.
- **Pin the Docker base image by digest**, add `npm ci --ignore-scripts`, and scan the image.
- **Document the trust model** for users: "your data lives on this device; protect it with a screen lock; sign-out does not erase it unless you choose wipe."
- **Dependency & secret scanning** in CI (OSV, gitleaks).

---

## 15. Final Security Readiness Assessment

**Not declared secure.** This is a well-built, local-first app whose architecture avoids most high-severity web/API risks, and whose network service is small and well-validated. After the three fixes applied this session, **no CRITICAL or confirmed HIGH remote vulnerability remains.**

- **Proxy service:** **production-ready** when deployed with `PROXY_ACCESS_TOKEN` (now enforced), behind TLS, image scanned.
- **Mobile app:** **production-ready for the single-owner-device case.** For users who share devices or face targeted local attackers, complete roadmap items 1–5 first; the dominant residual risk is on-device data/credential protection, best closed by DB-at-rest encryption (V-recommendation) plus V4/V5/V8.

**Stated residual risks:** legacy accounts still at 20k until re-hashed; plaintext DB at rest; reversible saved password; non-persistent lockout; data remanence after sign-out; manifest backup-opt-out not yet build-verified; iOS and live DAST not assessed.
