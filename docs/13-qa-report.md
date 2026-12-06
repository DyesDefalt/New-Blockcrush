# KuboSnap — Risk-Based QA & Hostile Red Team Report

**Document ID:** `docs/13-qa-report.md`  
**Audit Date:** 2026-12-05  
**Target Release:** KuboSnap (`com.kubosnap.app`, v1.0.0+1 MVP)  
**Audit Scope:** Full-stack hostile Red Team review (`docs/03-ai-prompt-pack.md` Prompt 12 & `docs/07-roadmap-and-backlog.md` §7) across `app/lib/`, `app/android/`, `app/web/`, `backend/functions/src/`, `firestore.rules`, `firestore.indexes.json`, `.github/workflows/ci.yml`, `docs/09-brand-naming-and-legal.md`, `docs/14-store-readiness.md`, `docs/privacy-policy.md`, and `docs/terms-of-service.md`.  
**Reviewer Posture:** Hostile Regulator (Google Play Policy / GDPR / UU PDP No. 27/2022 / COPPA) + Investigative Journalist + Burned Player.

---

## 1. Executive Summary & Verified Test Baseline

### 1.1 Live Verification Commands Run (2026-12-05)
All test counts and findings in this report come directly from inspecting source files and executing read-only verification commands in this workspace — zero fabricated outputs:

| Suite / Check | Command Executed | Result | Notes |
|---|---|---|---|
| **Flutter Static Analysis** | `flutter analyze` (`app/`) | **PASS** (`No issues found!` in `2.4s`) | Zero warnings/errors across `lib/` and `test/`. |
| **Flutter Unit, Game, Service & Widget Tests** | `flutter test --reporter compact` (`app/`) | **PASS** (`87 passed`, `0 failed` across 14 files) | Covers pure-Dart core, Flame game/pools, services, Pacer fail-closed UI, a11y layout at `360x800 @ 1.5x`, and monetization UI. |
| **Backend Cloud Functions Unit Tests** | `npm test` (`backend/functions/`) | **PASS** (`23 passed`, `0 failed` across 4 files) | Covers golden replay parity (`shared/golden_replays.json`), `submitRun`, `getLeaderboard`, `finalizeSeason`, `pacerEngine`, and `moderation`. **Caveat:** `test/rules.test.ts` is excluded from default `npm test` and CI (see **RT-15**). |
| **EN / ID Localization Parity** | Python ARB key diff (`app_en.arb` vs `app_id.arb`) | **PASS** (`240` keys EN / `240` keys ID, `0` drift) | Hardcoded English strings still exist inside Flame canvas popups (see **RT-16**). |
| **Trademark / Secrets Scan** | `rg` across `app/`, `backend/`, `firestore.rules`, `.github/`, `docs/14*`, `docs/privacy*`, `docs/terms*` | **MIXED** | Zero `"Block Blast"` / `"Block Crush"` strings and zero committed secrets/keys; residual `"blockcrush-v1:"` daily salt and repo root `Blockcrush.zip` remain (see **RT-11**). |

### 1.2 Findings Tally
- **Critical (Hard Ship Blockers):** **4** (`RT-01` – `RT-04`)
- **High (Must Fix Before Soft Launch):** **6** (`RT-05` – `RT-10`)
- **Medium (Should Fix Before Production):** **5** (`RT-11` – `RT-15`)
- **Low (Polish / Low-End Optimization / Doc Sync):** **3** (`RT-16` – `RT-18`)

**Bottom Line:** KuboSnap's **offline core engine** (`app/lib/core/*`, `app/lib/game/*`, `ParticlePool`, Okabe-Ito + shape glyphs, `PacerBadge` UI widget) is cleanly architected and heavily tested (`87` Flutter tests + `23` backend tests passing, bit-exact golden replay parity). However, the **client-to-backend integration boundary, IAP receipt validation, privacy/consent enforcement, and `< 13` minor protection contain critical broken wiring and policy misrepresentations** that make the current build a strict **NO-GO** for public release or soft launch until resolved.

---

## 2. Risk Matrix (All 20 Project Risks)

Legend: **Likelihood / Impact:** `Low` | `Medium` | `High` · **Status:** `PASS` | `PARTIAL` | `FAIL` | `BLOCKED (External)`

| # | Risk Area | Likelihood | Impact | Verified Automated Test & Code Evidence | Status | Linked Findings |
|---|---|---:|---:|---|---|---|
| **1** | **Core Rules** (8×8 bounds, overlap, clear, game over, rescue) | Low | High | `app/lib/core/board.dart`, `run_state.dart`; verified by `board_and_catalog_test.dart` & `run_engine_and_replay_test.dart` (rescue gate `>= 500`, 1/run, bottom-most row tie-break, drag cancel). | **PASS** | — |
| **2** | **Scoring** (formula, intersection single-count, combo/streak cap, overflow) | Low | High | `app/lib/core/scoring.dart` uses exact integer tenths `(base * comboTenths * streakTenths + 50) ~/ 100`, clamps at `2^53 - 1`; verified against all 5 GDD §3.5 examples in `scoring_and_generator_test.dart`. | **PASS** | — |
| **3** | **Piece Generator** (fairness, 0% dead tray, no 3-identical, soft pity cap) | Low | High | `app/lib/core/piece_generator.dart`; verified by 10,000-tray property test (`0%` dead trays, `0%` triple duplicates), 6/5 pity cap, and Daily pity-off in `scoring_and_generator_test.dart`. No monetization dependency. | **PASS** | — |
| **4** | **Daily Seed & Timezone** (deterministic SHA-256, UTC+7 rollover, 5m grace) | Medium | Medium | `app/lib/core/daily_seed.dart` & `backend/functions/src/types.ts:201-244`; verified in `bitmask64_and_rng_test.dart` & `submitRun.test.ts`. However, salt is still `'blockcrush-v1:'` (`tuning.dart:11`, `replayValidator.ts:7`) and `submitRun` client sends `dailyDateUtc7` instead of `date`. | **PARTIAL** | `RT-01`, `RT-11` |
| **5** | **Save & Migration** (atomic write, backup recovery, v0→v1) | Low | High | `app/lib/services/save_service_io.dart` (`save.json.tmp` → `flush` → `save.bak` → atomic `rename`), `save_service_web.dart`, `SaveMigrator` (`save_data.dart:612-679`); verified in `save_and_economy_integration_test.dart`. Missing persistence for `personalizedAdsConsent`, `sessionIndex`, `blockedUids`, and offline queue. | **PARTIAL** | `RT-05`, `RT-10`, `RT-12` |
| **6** | **Ads** (11-gate policy, caps, zero mid-game ads, release IDs) | High | High | `InterstitialPolicy` (`interstitial_policy.dart`) and UI ad-free gameplay/league verified in `monetization_ui_test.dart` & `ads_iap_consent_integration_test.dart`. **Broken in prod:** `sessionIndex` hardcoded `0` (`main.dart:78`) blocks all interstitials forever; `.github/workflows/ci.yml:148-152` omits `--dart-define=ADMOB_*_UNIT_ID`, shipping Google Test Ad Unit IDs in release AAB. | **FAIL** | `RT-07`, `RT-10` |
| **7** | **IAP** (Play Billing, confirmation dialog, receipt validation, restore) | High | High | Explicit confirmation dialog + SDK price rendering verified in `monetization_ui_test.dart`. **Broken in prod:** NO server `verifyReceipt` Cloud Function exists (`backend/functions/src/index.ts`), `main.dart:47` passes `receiptVerifier: null`, consumables get `completePurchase` without coin grant (`iap_service.dart:407-413`), `starter_pack` claims `"exclusive theme"` but grants Sunset, and Restore always shows `"Purchases restored"`. | **FAIL** | `RT-02`, `RT-13` |
| **8** | **Privacy & Consent** (UMP before AdMob, UU PDP/GDPR, data deletion) | High | High | Consent gate precedes AdMob init in `app_controller.dart:293`, and `AnalyticsPiiScrubber` (`analytics_service.dart:30-100`) strips PII keys/emails/IPv4. **Broken in prod:** `UmpConsentService` maps `obtained` & `notRequired` to `personalizedGranted`, falls back to `isAdSdkAllowed=true` on error (`consent_service.dart:95-150`); non-personalized choice is lost on restart #2; `deleteMyData()` does not delete Firestore/Auth data; legal dialogs show wrong text. | **FAIL** | `RT-04`, `RT-05`, `RT-09` |
| **9** | **Offline Resilience** (offline core play, analytics buffer, leaderboard queue) | Medium | Medium | Offline core Classic play and 50-event analytics ring buffer (`analytics_service.dart:104-216`) work cleanly. **Bug:** `FirebaseLeaderboardService.flushOfflineQueue()` (`leaderboard_service.dart:350-361`) clears `_offlineQueue` then breaks on first failure, **permanently dropping remaining queued runs**; queue is RAM-only. | **PARTIAL** | `RT-12` |
| **10** | **Low-End Performance** (`ParticlePool` cap 120, hot-path allocs, GPU) | Medium | Medium | `ParticlePool` hard cap `120` + pre-allocated `ParticleSlot` & `Paint` verified in `theme_and_pool_test.dart`; `BlockCellPainter` reuses `Paint`/`Path`. Minor GPU/GC churn remains: `FloatingTextPool` uses per-popup `canvas.saveLayer`, `kubosnap_game.dart:830-839` runs full-screen `saveLayer` on game-over desat, and `onDragUpdate` uses `canvasStartPosition`. Physical low-end device benchmark pending. | **PARTIAL** | `RT-17` |
| **11** | **Accessibility** (Okabe-Ito + glyphs, reduced motion, toggles, ≥48dp, ≥4.5:1, ≤3Hz, 1.5x) | Low | High | Verified across all 4 themes × 3 colorblind modes in `theme_and_pool_test.dart` (WCAG `>= 4.5:1`, 6 distinct glyphs), `kubosnap_game_test.dart` (shake `<= 4px`, 0 shake/particles/slow-mo in reduced motion), `accessibility_layout_test.dart` (`0` overflows at `360x800 @ 1.5x`, `>= 48dp` targets, live `Semantics` board summary), and `QuickA11ySheet` (`<= 2` taps). | **PASS** | — |
| **12** | **Localization** (EN/ID parity, formatting, zero hardcoded UI) | Medium | Low | All `240` ARB keys match 1:1 between `app_en.arb` and `app_id.arb`, and runtime switching is tested in `ftue_and_navigation_test.dart`. However, Flame canvas popups (`NEW BEST!`, `COMBO`, `STREAK`, `PERFECT!`) and `formatCountdown`/`formatScore` hardcode English formats (`kubosnap_game.dart`, `kubo_shell_widgets.dart`). | **PARTIAL** | `RT-16` |
| **13** | **Leaderboard Pacer Transparency** (immutable label, fail-closed, caps) | Medium | High | `PacerBadge` has zero disable flags (`pacer_badge.dart:11-54`); `LeagueFailClosedGuard` tested in `pacer_badge_test.dart`; Pacer lifecycle & caps tested in `pacerAndModeration.test.ts`. **Gaps:** `_DailyRankTab` (`league_screen.dart:535-591`) lacks `LeagueFailClosedGuard`; `finalizeSeason.ts` omits `enforcePacerTopCaps` while `getLeaderboard.ts:200` applies it; remote `leaderboard_enabled` kill switch is dead code. | **PARTIAL** | `RT-08`, `RT-10`, `RT-14` |
| **14** | **Replay Anti-Cheat & Server Validation** (golden vectors, App Check, top-N) | High | High | 7 `shared/golden_replays.json` vectors pass bit-identically in Dart (`run_engine_and_replay_test.dart`) & TS (`goldenReplays.test.ts`). **Broken in prod:** Client never activates `FirebaseAppCheck` (`main.dart`) while server requires `enforceAppCheck: true`; `submitRun` & `getLeaderboard` wire schemas & regions mismatch (`asia-southeast2` vs `us-central1`); ranks `#11+` are never replay-validated and win coins; rejected update destroys previous valid best score. | **FAIL** | `RT-01`, `RT-08` |
| **15** | **Season Rollover** (idempotent lock, promotions, coin delivery) | High | High | `acquireSeasonLock` and `awardedSeasons` idempotency verified in `leaderboardAndSeason.test.ts`. **Gaps:** `FirestoreLeaderboardStore.runTransaction` (`store.ts:297-299`) ignores `tx` (non-transactional); `finalizeSeason.ts:207-211` writes coin awards to unreadable `players_private/{uid}` with **zero client claim callable**; `listDailyEntries` has no `.limit()` (300k reads/req at 100k DAU). | **FAIL** | `RT-06`, `RT-08` |
| **16** | **Display Name Moderation** (filter, report, block, opt-out) | High | Medium | 14-char cap, profanity/URL/phone tests pass in `pacerAndModeration.test.ts`. **Broken in prod:** `reportPlayer` sends mismatched field (`reasonCategory`) & mismatched enum values (`offensive_name` vs `inappropriate_name`) and UI falsely shows `"Report submitted"`; `setDisplayName` & `optOutLeaderboard` client adapters misparse response (`ok`/`accepted` absent); leetspeak `P4cer-01`/`Adm1n` bypasses server impersonation regex; `blockedUids` resets on app restart. | **FAIL** | `RT-01`, `RT-12`, `RT-14` |
| **17** | **Secrets & Build Security** (zero secrets in repo, Firestore rules, R8) | Medium | High | Zero committed keys/tokens; `.gitignore` protects `.jks`/`key.properties`/`google-services.json`; `firestore.rules` denies all client writes and locks admin collections. **Gaps:** `build.gradle.kts` silently falls back to debug keystore & test AdMob App ID in `release` with no R8 minification; CI release job lacks AdMob unit dart-defines. | **PARTIAL** | `RT-07`, `RT-15` |
| **18** | **IP & Trademark Clearance** (`KuboSnap`, zero competitor marks, licenses) | Medium | High | Zero `"Block Blast"` / `"Block Crush"` occurrences; 100% own procedural audio & icons logged in `docs/09` §14; 0 GPL/AGPL dependencies. **Gaps:** Residual `'blockcrush-v1:'` daily salt in Dart/TS, `firestore.rules:7` comment, root `Blockcrush.zip`, boilerplate `web/manifest.json`, missing in-app `Settings → Open Source Licenses`, and formal DJKI/USPTO trademark search pending. | **PARTIAL** | `RT-09`, `RT-11`, `RT-18` |
| **19** | **Minor Protection** (`< 13` restrictions, COPPA, UU PDP Art. 25, Families) | High | High | `MaxAdContentRating.g` is set (`ad_service.dart:104`), zero chat/DM/loot boxes exist. **Broken in prod:** No age gate exists; `isChildAccount` is never set to `true`, `main.dart:47` always passes `isChildAccount: false` to immutable `AdMobAdService`/`UmpConsentService`, and global leaderboards / display names are never disabled for `< 13` despite explicit claims in `docs/privacy-policy.md:87-89` and `docs/14-store-readiness.md:234`. | **FAIL** | `RT-03` |
| **20** | **Build & CI Pipeline** (lint, unit tests, emulator rules, release AAB) | Medium | High | `.github/workflows/ci.yml` runs format, `flutter analyze`, `flutter test`, APK debug, Web release, TS build, and Vitest. **Gaps:** `test/rules.test.ts` is excluded from `npm test` and never executed in CI; `release-android` omits `--dart-define=ADMOB_*_UNIT_ID`; external deployment/signing/Play Console credentials are not provisioned. | **PARTIAL** | `RT-07`, `RT-15` |

---

## 3. Prompt 12 — Hostile Red Team Findings

> *Reviewed as a hostile regulator, investigative journalist, and burned player. Every finding below is backed by direct code/document evidence observed in this repository.*

### CRITICAL Findings (Hard Ship Blockers)

#### RT-01 — Client–Backend Leaderboard Wire Contract, Region & App Check Mismatch Breaks 100% of Live Online Features
- **Severity:** **Critical**
- **Evidence:**
  - *Missing App Check activation on client:* All 5 callables enforce `{ enforceAppCheck: true }` (`backend/functions/src/submitRun.ts:594`, `backend/functions/src/getLeaderboard.ts:242`, `backend/functions/src/moderation.ts:300,306,312`), and `firebase_app_check: ^0.5.2` is in `app/pubspec.yaml:29`, yet `FirebaseAppCheck.instance.activate(...)` is **never invoked anywhere in `app/lib/`** (`app/lib/main.dart:21-36`).
  - *Region mismatch:* `FirebaseLeaderboardService` defaults to `region: 'asia-southeast2'` (`app/lib/services/leaderboard_service.dart:63,86`), whereas all 5 backend `onCall` exports omit `region` and deploy to default `us-central1` → HTTP 404 on every call.
  - *`submitRun` payload mismatch:* Client sends `{ 'replay': submission.replay.toJson(), 'durationMs': ..., 'dailyDateUtc7': ... }` (`app/lib/services/leaderboard_service.dart:154-159`); backend `validateSubmitRequestShape` (`backend/functions/src/submitRun.ts:31-42,72-138`) reads flat top-level `data.mode`, `data.seedHex`, `data.placements`, `data.score`, `data.lines`, `data.rescues`, `data.date` → rejects 100% of runs with `invalid-argument`.
  - *`getLeaderboard` request/response mismatch:* Client sends `{ 'tab': query.tab.name, 'dailyDateUtc7': ... }` and parses `data['entries']`, `data['totalPlayers']`, `data['season']`, `entry['submittedAtUtc']` (`app/lib/services/leaderboard_service.dart:222-249,406-423`); backend expects `{ type: 'league' | 'daily', date }` and returns `{ rows, totalEntries, seasonId, tier, submittedAt }` (`backend/functions/src/getLeaderboard.ts:15-52,85-93,228-239`).
  - *Moderation callables mismatch + silent lie:* Client `reportPlayer` sends `'reasonCategory'` with values `'offensive_name'`, `'suspected_cheat'`, `'impersonation'` (`app/lib/services/leaderboard_service.dart:331-334`, `app/lib/ui/screens/league_screen.dart:724-733`), while backend validates `req.reason` against `'inappropriate_name'`, `'cheating'`, `'other'` (`backend/functions/src/moderation.ts:228-238,260`). Furthermore, `setDisplayName`, `optOutLeaderboard`, and `reportPlayer` on the client require `data['ok'] == true || data['accepted'] == true` (`leaderboard_service.dart:290,309,336`), which backend never returns (`moderation.ts:185,222,294`). Worse, `league_screen.dart:747-753` ignores the `bool` result and displays *"Report submitted"* anyway.
- **Harm:** Every competitive feature fails completely in production (`submitRun`, Weekly League, Daily Rank, display-name sync, opt-out, and abuse reporting). Players reporting abusive/harassing display names are falsely told their report succeeded when 0 reports ever reach the server.
- **Concrete Fix:**
  1. Call `await FirebaseAppCheck.instance.activate(androidProvider: kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug)` immediately after `Firebase.initializeApp()` in `app/lib/main.dart`.
  2. Set `region: 'asia-southeast2'` explicitly on all backend `onCall` and `onSchedule` exports (or align client to the deployed region).
  3. Define a single canonical JSON wire contract (matching `submitRun.ts`, `getLeaderboard.ts`, `moderation.ts`) in `FirebaseLeaderboardService`, map report reason enums (`inappropriate_name`/`cheating`/`other`), check real response fields (`reportId`, `displayName`, `leaderboardOptOut`), and show an error snackbar if `reportPlayer` returns `false`.
  4. Add an end-to-end Flutter-to-Functions contract test running against the Firebase Emulator Suite.
- **Owner:** Tech Lead (Client Services + Backend).
- **Residual Risk:** Low once contract tests run in CI against the Functions emulator.

#### RT-02 — IAP Receipt Validation Backend Missing & Consumables Completed Without Granting Coins
- **Severity:** **Critical**
- **Evidence:**
  - `backend/functions/src/index.ts:7-11` exports zero IAP verification functions (`verifyReceipt` / `verifyPurchase` does not exist).
  - `app/lib/main.dart:47` calls `ServiceRegistry.production()` without a `receiptVerifier`, leaving `PlayBillingIapService.receiptVerifier == null` (`app/lib/services/service_registry.dart:45,55`).
  - `app/lib/services/iap_service.dart:294-296,403-420`: `buyConsumable` defaults to `autoConsume: true` on Android, and when `receiptVerifier == null`, `_verifyAndComplete` logs `"Receipt validation server unavailable — entitlement marked pending"`, returns `IapPurchaseStatus.pending` **without granting coins or entitlements**, AND still executes `await _iap!.completePurchase(details)` for consumables (lines `407-413`).
  - `docs/14-store-readiness.md:232` inaccurately marks *"server receipt validation active"* as `[x] Code Ready`.
- **Harm:** Paying players are billed real money via Google Play, receive **zero coins and zero Remove Ads**, and consumable coin purchases are consumed/completed so Google Play won't even auto-refund after 3 days. High risk of mass chargebacks, consumer fraud complaints, and Google Play Payments policy suspension.
- **Concrete Fix:**
  1. Implement an authenticated, App-Check-protected `verifyPlayPurchase` Cloud Function that validates `purchaseToken` via Google Play Developer API (`androidpublisher.purchases.products.get`), records idempotent receipt state in Firestore (`iap_receipts/{tokenHash}`), and returns verified entitlement status.
  2. Wire `receiptVerifier` in `ServiceRegistry.production()`, pass `autoConsume: false` to `buyConsumable`, and **NEVER** call `completePurchase` or consume a purchase until server verification returns `true` (so Play auto-refunds unacknowledged purchases after 72h if verification fails).
  3. Verify full purchase, pending, cancel, and restore flows using Google Play License Testers before launch.
- **Owner:** Backend + Monetization Lead.
- **Residual Risk:** Low once server verification and Play sandbox testing are verified; ongoing risk of Play API quota/credential expiry mitigated by monitoring.

#### RT-03 — Minor Protection (`< 13` Age Gate, Child Ad Tagging & Global Leaderboard Lockout) Unimplemented Despite Explicit Policy Claims
- **Severity:** **Critical**
- **Evidence:**
  - `docs/privacy-policy.md:87-89`, `docs/terms-of-service.md:73`, and `docs/14-store-readiness.md:195,234` explicitly promise (and mark `[x] Verified`): *"For users identified as under 13: personalized/behavioral advertising is strictly disabled ... Global leaderboards and public custom display names are disabled."*
  - Code audit (`rg isChildAccount app/lib/`): `FlagsSaveData.isChildAccount` (`app/lib/core/save_data.dart:448`) defaults to `false` and is **never mutated to `true` anywhere in the codebase** (no age gate exists on `ConsentScreen`, `SplashScreen`, or `SettingsScreen`).
  - Even if `SaveData.flags.isChildAccount` were `true`, `app/lib/main.dart:47` instantiates `ServiceRegistry.production()` with hardcoded `isChildAccount: false` BEFORE `save.load()` runs! Because `AdMobAdService.isChild` (`app/lib/services/ad_service.dart:42`) and `UmpConsentService.isChildAccount` (`app/lib/services/consent_service.dart:14`) are `final bool`, `AgeRestrictedTreatment.child` and `tagForUnderAgeOfConsent: true` can **never be enabled** in production.
  - Neither `AppController` (`app/lib/ui/app_controller.dart:401-417,721,1151`) nor `LeagueScreen` (`app/lib/ui/screens/league_screen.dart:17-96`) checks `_save.flags.isChildAccount` to block global leaderboards, `submitRun`, or public display names.
- **Harm:** Children under 13 can tap "Allow Personalized Ads" on `ConsentScreen`, receive behavioral tracking without parental consent, and enter public leaderboards with custom display names — violating **COPPA**, **Indonesia UU PDP Pasal 25**, **Google Play Families / Mixed-Audience rules**, and creating a **false statement in the published Privacy Policy**.
- **Concrete Fix:**
  1. Add a neutral age-screening gate (e.g., birth year selector without biasing answers) prior to `ConsentScreen` and prior to any AdMob/UMP/Firebase Analytics initialization.
  2. Persist `isChildAccount` in `SaveData.flags` and make `isChild` dynamically updatable on `AdMobAdService` (re-calling `updateRequestConfiguration(ageRestrictedTreatment: AgeRestrictedTreatment.child, maxAdContentRating: MaxAdContentRating.g)`) and `UmpConsentService` (`tagForUnderAgeOfConsent: true`).
  3. When `isChildAccount == true`, skip personalized consent entirely (force non-personalized `G`-rated ads only), hide/disable global `LeagueScreen` & `submitRun` & custom display-name editing, and disable behavioral analytics.
- **Owner:** Product + Client Lead + Legal Counsel.
- **Residual Risk:** Medium (self-declared age gates can be bypassed by children entering a false year, which is the recognized industry standard for mixed-audience 13+ apps when paired with `G`-rated family-safe defaults).

#### RT-04 — In-App "Delete My Data" Does Not Delete Server Data or Anonymous Firebase UID & Does Not Revoke Analytics Consent
- **Severity:** **Critical**
- **Evidence:**
  - `docs/privacy-policy.md:133-135` & `docs/14-store-readiness.md:194` promise: *"Confirm deletion. This immediately removes your Firestore player profile, custom display name, and active leaderboard entries, signs out/deletes your anonymous Firebase UID..."*
  - `app/lib/ui/app_controller.dart:1269-1281` (`deleteMyData()`):
    ```dart
    await services.leaderboard.setOptOut(true);
    await services.save.delete();
    ...
    services.analytics.logEvent('data_deleted');
    ```
  - No `deleteUserData` Cloud Function exists in `backend/functions/src/index.ts`, and `firestore.rules` denies all client deletes (`allow write: if false`). Consequently, `players/{uid}` (including the user's custom display name), `players_private/{uid}`, `entries/{seasonId}_{uid}`, `daily/{date}/entries/{uid}`, `replays_private/*`, and the Firebase Auth user are **never deleted**.
  - Furthermore, `deleteMyData()` never calls `services.analytics.setConsentGranted(false)` or `FirebaseAuth.instance.currentUser?.delete()`, and immediately emits an analytics event after the user requested deletion.
- **Harm:** Direct violation of **Google Play's Account/Data Deletion Policy**, **GDPR Art. 17 (Right to Erasure)**, and **Indonesia UU PDP Pasal 8**, compounded by displaying *"Your data deletion request has been processed"* (`settings_screen.dart:372`).
- **Concrete Fix:**
  1. Add a `deleteUserData` Cloud Function (`region: 'asia-southeast2'`, `enforceAppCheck: true`) that deletes `players/{uid}`, active `entries/{seasonId}_{uid}`, `daily/*/entries/{uid}`, `replays_private/*`, scrubs `players_private/{uid}` (retaining only a salted ban hash if banned), and calls `admin.auth().deleteUser(uid)`.
  2. In `AppController.deleteMyData()`, call `deleteUserData` first (displaying an honest offline/retry error if unreachable instead of falsely claiming success), revoke `analytics.setConsentGranted(false)`, delete local save, reset consent state, and sign out.
- **Owner:** Backend + Privacy Lead.
- **Residual Risk:** Low once verified with an end-to-end deletion test against Firestore + Auth emulator.

---

### HIGH Findings (Must Fix Before Soft Launch)

#### RT-05 — GDPR/UMP Consent Mapping Bug, Offline Fail-Open Ads, Asymmetric Consent UI & Non-Personalized Choice Lost on Restart
- **Severity:** **High**
- **Evidence:**
  - `app/lib/services/consent_service.dart:143-150`: `_resolveStatusFromUmp()` unconditionally maps `gma.ConsentStatus.obtained` and `notRequired` to `ConsentStatus.personalizedGranted`. Under Google UMP / IAB TCF v2.2, `ConsentStatus.obtained` is returned **even when an EEA user clicked "Do not consent"**. Passing `AdRequest(nonPersonalizedAds: false)` in that state violates GDPR/ePrivacy.
  - `app/lib/services/consent_service.dart:95-99`: Catching any UMP timeout/offline error sets `_status = ConsentStatus.nonPersonalizedOnly`, for which `isAdSdkAllowed` is `true` (`lines 36-38`), initializing AdMob even when `canRequestAds()` was never verified.
  - `app/lib/core/save_data.dart:444-455` + `app/lib/ui/app_controller.dart:300,324-379`: `FlagsSaveData` stores only `bool consentGranted` (not whether the user chose personalized vs non-personalized). On launch #2, `boot()` calls `_initializeConsentedServices()` with `forceNonPersonalized: null`. Outside EEA (e.g., Indonesia), UMP returns `notRequired` → `UmpConsentService` maps it to `personalizedGranted`, **silently turning personalized ads ON for a user who explicitly tapped "Use Non-Personalized Ads" on launch #1**!
  - `app/lib/ui/screens/consent_screen.dart:59-83`: "Allow Personalized Ads" uses a high-emphasis `FilledButton`, while "Use Non-Personalized Ads" uses a lower-emphasis `OutlinedButton`. EU data protection authorities (CNIL/EDPB) classify asymmetric consent buttons as a manipulative dark pattern.
- **Harm:** Unlawful behavioral ad profiling of users who explicitly declined personalized ads (UU PDP Art. 20, GDPR Art. 6(1)(a)); regulatory dark-pattern findings in EEA/UK.
- **Concrete Fix:**
  1. Persist `personalizedAdsAllowed` (`bool`, default `false`) in `FlagsSaveData`.
  2. Never override an explicit `personalizedAdsAllowed == false` user choice on restart, even if UMP reports `notRequired` or `obtained`.
  3. On UMP error when `canRequestAds()` has not returned `true`, fail-closed to `ConsentStatus.denied` (`isAdSdkAllowed == false`) until connectivity returns.
  4. Style both buttons on `ConsentScreen` with identical visual weight (both `FilledButton.tonal` or both `OutlinedButton` with equal height/color).
- **Owner:** Client Services + Privacy Lead.
- **Residual Risk:** Low.

#### RT-06 — Non-Transactional `FirestoreLeaderboardStore.runTransaction` & Unbounded Daily Full-Collection Scans
- **Severity:** **High**
- **Evidence:**
  - `backend/functions/src/store.ts:297-299`:
    ```ts
    async runTransaction<T>(fn: (txStore: LeaderboardStore) => Promise<T>): Promise<T> {
      return this.db.runTransaction(async () => fn(this));
    }
    ```
    The Firestore `Transaction` parameter `tx` is **discarded**, and `fn(this)` performs raw non-transactional `this.db` reads/writes!
  - `backend/functions/src/store.ts:235-244` (`listDailyEntries`): Queries the entire `daily/{date}/entries` subcollection with **zero `.limit()`**. Both `getLeaderboard.ts:100-105` and `submitRun.ts:378` read every document in `daily/{date}/entries` and then pass all UIDs into `db.getAll(...refs)` on `players` AND `players_private`.
- **Harm:**
  1. Concurrent requests can bypass the 1-attempt Daily Challenge lock (`submitRun.ts:337-376`), clobber a higher Classic score with a lower one (`submitRun.ts:451-518`), or overflow a cohort above 50 members (`submitRun.ts:240-265`).
  2. At 100k DAU, a single `getLeaderboard(daily)` or `submitRun(daily_scored)` triggers ~300,000 Firestore reads, blowing up monthly GCP bills and crashing Cloud Functions via memory/timeout limits.
- **Concrete Fix:**
  1. Implement a transaction-bound `FirestoreTxStore(db, tx)` that uses `tx.get`, `tx.set`, `tx.update`, and `FieldValue.increment(1)` for cohort `memberCount`, ensuring reads precede writes per Firestore rules.
  2. Add `.limit(LIMITS.dailyLeaderboardLimit)` (`100`) to `listDailyEntries` for public leaderboard views, and maintain an atomic daily counter/bucket summary document (`daily/{date}`) for O(1) percentile computation instead of scanning all entries.
- **Owner:** Backend Lead.
- **Residual Risk:** Low once load-tested at simulated 10k–100k daily entries.

#### RT-07 — Release CI Pipeline Ships Test AdMob Unit IDs & Gradle Release Silently Falls Back to Debug Signing / Test App ID
- **Severity:** **High**
- **Evidence:**
  - `app/lib/services/ad_service.dart:11-31`: `AdUnitIds` reads `ADMOB_BANNER_UNIT_ID`, `ADMOB_INTERSTITIAL_UNIT_ID`, and `ADMOB_REWARDED_UNIT_ID` from `--dart-define`, defaulting to Google's test ad unit IDs (`ca-app-pub-3940256099942544/...`).
  - `.github/workflows/ci.yml:148-152`: Runs `flutter build appbundle --release` with `ADMOB_APP_ID` env var ONLY — **zero `--dart-define=ADMOB_*_UNIT_ID=...` arguments are passed**. Every CI-built release AAB will ship with hardcoded Google Test Ad Unit IDs!
  - `app/android/app/build.gradle.kts:32-37,74-83`: Silently falls back to test `ADMOB_APP_ID` (`ca-app-pub-3940256099942544~3347511713`) and `signingConfigs.getByName("debug")` in `buildTypes.release` if env/keystore is missing, and omits R8 code shrinking (`isMinifyEnabled = true`, `isShrinkResources = true`).
- **Harm:** Production release serves test ads (violating AdMob production readiness & yielding \$0 ad revenue); missing Gradle guard allows accidentally shipping a debug-signed or un-obfuscated release artifact.
- **Concrete Fix:**
  1. Pass `--dart-define=ADMOB_BANNER_UNIT_ID=${{ secrets.ADMOB_BANNER_UNIT_ID }}` (plus interstitial and rewarded) in `.github/workflows/ci.yml` and fail the job if any are empty.
  2. Add a release-mode assertion/guard in `build.gradle.kts` (abort `bundleRelease`/`assembleRelease` when `!hasReleaseKeystore` or when `resolvedAdmobAppId` starts with `ca-app-pub-3940256099942544`) and enable R8 (`isMinifyEnabled = true`, `isShrinkResources = true`) with Keep rules for Play Billing/AdMob/Firebase.
- **Owner:** DevOps / Release Engineer.
- **Residual Risk:** Low.

#### RT-08 — Anti-Cheat Gaps: Unverified Ranks `#11+`, Overwritten Valid Best Score on Failed Audit, Pacer Rank Divergence & Unclaimable League Coin Rewards
- **Severity:** **High**
- **Evidence:**
  - *Rank `#11+` bypass:* `backend/functions/src/submitRun.ts:543-576` runs `validateReplay()` ONLY for top-10 ranks or `score / durationSec > 500`. A modified client submitting a forged score that places `#11` with a fake `durationMs` stays `replayStatus: 'pending'` forever, is displayed on the leaderboard (`getLeaderboard.ts:191`), and is awarded Weekly League coins at season close (`finalizeSeason.ts:77,116`).
  - *Destroyed legitimate best score:* `submitRun.ts:496,513-516,569-574` overwrites the player's existing verified entry inside the transaction before auditing; if the new submission fails `validateReplay()`, lines `569-574` mark the entry `rejected`/`flagged: true` and **never restore `txResult.previousValidEntry`** (computed at line 513 and unused!).
  - *Rank divergence between view and payout:* `getLeaderboard.ts:200` applies `enforcePacerTopCaps(visible)` before assigning ranks, whereas `finalizeSeason.ts:83-85` does **not** — a player shown as Rank `#2` (promotion + Top-3 badge) in-app can be finalized at a lower rank behind uncapped Pacers.
  - *Unclaimable Weekly League coins:* `finalizeSeason.ts:207-211` credits `coinsAwardedTotal` into `players_private/{uid}`, which clients are forbidden to read (`firestore.rules:420`), and **no callable function exists** for the app to fetch or claim awarded Weekly League coins!
- **Harm:** Cheaters farm coins in ranks 11–50; legitimate players lose their season standing on any transient replay mismatch; players see one rank all week and receive another at season end — and never actually receive their promised Weekly League coin payout.
- **Concrete Fix:**
  1. Run deterministic `validateReplay()` synchronously on **all** leaderboard submissions (or enqueue a mandatory Cloud Task that validates every `pending` entry before `finalizeSeason` runs; pure-TS replay of 200 placements executes in `< 2ms`) — reject forged scores BEFORE mutating the player's existing valid entry.
  2. Apply `enforcePacerTopCaps` identically in `finalizeSeasonCohort` (or ensure Pacers never occupy promotion/reward ranks ahead of qualifying humans).
  3. Add a `claimPendingSeasonRewards` callable that returns unclaimed season payouts and marks them claimed atomically, synced into `AppController`.
- **Owner:** Backend Lead.
- **Residual Risk:** Medium (offline client coin balances remain locally tamperable without a full server-authoritative wallet, which is an accepted MVP trade-off since coins cannot buy leaderboard rank).

#### RT-09 — In-App Privacy Policy & Terms of Service Dialogs Display Stub/Wrong Text; Open Source Licenses & Support ID Missing
- **Severity:** **High**
- **Evidence:**
  - `app/lib/ui/screens/consent_screen.dart:90-95` and `app/lib/ui/screens/settings_screen.dart:232-240`: Tapping **"Privacy Policy"** opens `showLegalDialog` with `body: l10n.consentBody` — a 2-sentence ad summary lacking retention windows, SDK partners, user rights, and deletion instructions.
  - `app/lib/ui/screens/settings_screen.dart:241-249`: Tapping **"Terms of Service"** opens `showLegalDialog` with `body: l10n.leagueHowRankingBody` (**the Weekly League ranking explanation, not Terms of Service!**).
  - `docs/terms-of-service.md:32` & `docs/09-brand-naming-and-legal.md:368` state open-source licenses are accessible at **Settings → Open Source Licenses** (`showLicensePage`), and `docs/privacy-policy.md:137` / `docs/terms-of-service.md:96` direct users to **Settings → About / Support ID** — neither menu item exists in `app/lib/ui/screens/settings_screen.dart`.
- **Harm:** Fails Google Play Privacy Policy accessibility requirements, violates MIT/BSD/Apache-2.0 attribution terms, confuses/misleads players opening Terms of Service, and breaks the documented Fair Play appeal & email deletion flows.
- **Concrete Fix:**
  1. Wire **Privacy Policy** and **Terms of Service** tiles to launch the live HTTPS URLs (`https://kubosnap.app/privacy`, `https://kubosnap.app/terms`) with accurate bundled offline summaries in `app_en.arb` / `app_id.arb`.
  2. Add **Open Source Licenses** (`showLicensePage(context: context, applicationName: l10n.appTitle, applicationVersion: '1.0.0')`) and **About / Support ID** (displaying version + copyable anonymous Firebase UID) to `SettingsScreen`.
- **Owner:** UI Lead + Legal/Compliance.
- **Residual Risk:** Low.

#### RT-10 — Hardcoded `sessionIndex = 0` Permanently Blocks Interstitials & Remote `leaderboard_enabled` Kill Switch Is Dead Code
- **Severity:** **High**
- **Evidence:**
  - `app/lib/main.dart:35,78`: `KuboSnapApp` initializes `sessionIndex = 0` and never persists or increments session count across app launches. `evaluateInterstitial` (`app/lib/core/interstitial_policy.dart:99-101`) blocks whenever `sessionIndex <= 0` (`InterstitialBlockReason.firstSession`). Result: **interstitial ads will never display in production** (0% fill).
  - `app/lib/services/remote_config_service.dart:22,45` defines `RemoteConfigKeys.leaderboardEnabled = 'leaderboard_enabled'`, and `docs/14-store-readiness.md:238` marks *"Remote Config kill switch"* as `[x] Verified`, yet `rg leaderboardEnabled app/lib/` confirms it is **never read anywhere** in `AppController`, `HomeScreen`, or `LeagueScreen`.
- **Harm:** During a live incident (e.g., cheat wave or Pacer label bug — `docs/05` §12), operators cannot remotely shut off leaderboards without pushing an app store update; planned interstitial monetization is silently dead on launch.
- **Concrete Fix:**
  1. Add `sessionCount` to `SaveData` (incremented once per cold boot in `AppController.boot()`), passing `sessionIndex: _save.player.sessionCount - 1` into `evaluateInterstitial`.
  2. Check `services.remoteConfig.getBool(RemoteConfigKeys.leaderboardEnabled, true)` in `AppController`, `HomeScreen`, and `LeagueScreen`: when `false`, display `l10n.leagueMaintenanceNotice` and suppress `submitRun`/`getLeaderboard` calls.
- **Owner:** Client Lead.
- **Residual Risk:** Low.

---

### MEDIUM Findings (Should Fix Before Production)

#### RT-11 — Residual Legacy `"blockcrush"` Strings in Daily Salt, Comments, Repo Root & Web Boilerplate (R1 / S2 Hygiene) — **RESOLVED (`D-016`)**
- **Severity:** **Medium** *(Historical Wave 4 Finding — **RESOLVED in `D-016`**)*
- **Historical Wave 4 Evidence (Pre-Fix):**
  - `app/lib/core/tuning.dart:11` (`static const String dailySalt = 'blockcrush-v1:';`), `backend/functions/src/replayValidator.ts:7` (`export const DAILY_SALT = 'blockcrush-v1:';`), and `app/lib/services/remote_config_service.dart:44` (`dailySeedSalt: 'blockcrush-v1'`).
  - `firestore.rules:7`: `// KuboSnap (New-Blockcrush) — Cloud Firestore Security Rules`.
  - Repository root contains `./Blockcrush.zip` (legacy source archive preserved per Phase 0.2 instruction) and leftover `./firestore-debug.log`.
  - `app/web/index.html:21,38,44` and `app/web/manifest.json:2,3,8` previously contained Flutter starter text (`"A new Flutter project."`, lowercase `"kubosnap"`).
- **Harm:** Violates R1/S2 hygiene (*zero competitor/colliding marks in code or metadata*); changing `dailySalt` after launch would break deterministic Daily Challenge parity across versions, so it had to be changed **before** v1.0.0 ships.
- **Resolution Applied (`D-016`):** Migrated `dailySalt` / `DAILY_SALT` / `RemoteConfigKeys.defaults[dailySeedSalt]` in lockstep to `'kubosnap-v1:'` / `'kubosnap-v1'`, regenerated `shared/golden_replays.json` with identical Dart & TypeScript verification, cleaned `app/lib/core/leaderboard_models.dart`, `firestore.rules`, `app/web/index.html`, `app/web/manifest.json`, and all documentation (`README.md`, `docs/01`–`docs/14`) to **`KuboSnap` (`com.kubosnap.app`)**, and generated the full studio KuboSnap brand asset suite. Only the root legacy archive `Blockcrush.zip` is preserved per Phase 0.2 instruction.
- **Owner:** Tech Lead + Brand/Release.
- **Residual Risk:** Low (formal DJKI/USPTO/EUIPO trademark registration for `KuboSnap` remains an external Gate B legal action).

#### RT-12 — Offline Queue Silently Drops Runs on Partial Flush Failure & Blocked Player List Is Lost on Restart
- **Severity:** **Medium**
- **Evidence:**
  - `app/lib/services/leaderboard_service.dart:350-361`: `flushOfflineQueue()` copies `_offlineQueue` to `pending`, clears `_offlineQueue`, then loops over `pending`. On the first item returning `queuedOffline == true`, `submitRun` re-queues ONLY that one item and `break` exits — **silently discarding `pending[i+1..end]` forever**.
  - Both `_offlineQueue` (`leaderboard_service.dart:55`) and `_blockedUids` (`app/lib/ui/app_controller.dart:62,1190-1194`) are purely in-memory; app termination loses queued offline high scores and unblocks every previously blocked user.
- **Harm:** Offline players lose legitimately earned scores; users who blocked an offensive player see them reappear immediately after restarting the app.
- **Concrete Fix:** Re-queue remaining unattempted items on `queuedOffline` break; persist `blockedUids` (and a bounded list of up to 5 pending offline `RunSubmission`s) inside `SaveData`.
- **Owner:** Client Services Lead.
- **Residual Risk:** Low.

#### RT-13 — Misleading `"Starter Pack"` Description (`"exclusive theme"` Grants Non-Exclusive Sunset) & Unconditional `"Purchases restored"` Toast
- **Severity:** **Medium**
- **Evidence:**
  - `app/lib/services/iap_service.dart:143-144`: `IapCatalog.localizedMockCatalog` describes `starter_pack` as `"One-time 800 coins + exclusive theme."`, whereas `app/lib/ui/app_controller.dart:1072-1073` unlocks `'sunset'` (available to anyone for 2,500 coins or `theme_sunset` IAP; `app_en.arb:489` accurately says `"Sunset Theme"`). Similarly, `remove_ads_bundle` (`app_controller.dart:1063-1065`) always grants `'sunset'` with no credit/choice if already owned.
  - `app/lib/ui/screens/shop_screen.dart:216-222` & `app/lib/ui/screens/settings_screen.dart:194-200` always display `l10n.shopRestoreSuccess` (`"Purchases restored."`) even when `restorePurchases()` returns an empty list or billing is unavailable.
- **Harm:** Claiming an `"exclusive theme"` in Play Console SKU copy when the theme is sold separately breaches `S11` (honest claims) and consumer protection rules; unconditional restore toast misleads users troubleshooting missing entitlements.
- **Concrete Fix:** Update `IapCatalog` and Play Console `starter_pack` description to state `"Sunset Theme"` explicitly (or add a dedicated exclusive theme); handle `remove_ads_bundle` when `sunset` is already owned (e.g., unlock `neon` if unowned); check restored result count/statuses before displaying restore feedback.
- **Owner:** Monetization + UI Lead.
- **Residual Risk:** Low.

#### RT-14 — Daily Rank Tab Missing `LeagueFailClosedGuard` & Leetspeak Impersonation Bypass (`P4cer-01`, `Adm1n`, `Kub0Snap`)
- **Severity:** **Medium**
- **Evidence:**
  - `app/lib/ui/screens/league_screen.dart:535-591`: `_DailyRankTab` renders `_LeaderboardEntryTile` directly without wrapping in `LeagueFailClosedGuard` (unlike `_WeeklyLeagueTab` at line 276).
  - `app/lib/core/leaderboard_models.dart:355-367` (`DisplayNameValidator`): Does not normalize leetspeak (`0/1/3/4/5/7`), allowing `f4ck`, `4nj1ng`, `p4c3r` through client validation.
  - `backend/functions/src/moderation.ts:105-115`: Runs `IMPERSONATION_PATTERNS` on raw `sanitized` BEFORE `normalizeForProfanityCheck`, allowing `P4cer-01`, `Adm1n`, and `Kub0Snap` to pass server validation!
- **Harm:** Bad actors can impersonate `"P4cer-01"` bots or `"Adm1n"`/`"Kub0Snap"` staff on public leaderboards; inconsistent fail-closed protection across tabs.
- **Concrete Fix:** Wrap `_DailyRankTab` in `LeagueFailClosedGuard`; apply leetspeak normalization to **both** profanity and impersonation checks in Dart (`DisplayNameValidator`) and TypeScript (`validateDisplayName`).
- **Owner:** Backend + UI Lead.
- **Residual Risk:** Low (determined trolls can always invent novel slang, mitigated by working Report + persisted Block controls).

#### RT-15 — Firestore Rules Tests Excluded from CI & Missing Crashlytics SDK
- **Severity:** **Medium**
- **Evidence:**
  - `backend/functions/package.json:11` sets `"test": "vitest run --exclude test/rules.test.ts"`, and `.github/workflows/ci.yml:90-91` only runs `npm test` — `firestore.rules` is never tested in CI.
  - `docs/07-roadmap-and-backlog.md:20` lists Crashlytics as MVP Must Have and `docs/14-store-readiness.md:183` describes Firebase crash diagnostics, yet `app/pubspec.yaml` does not include `firebase_crashlytics`.
- **Harm:** Future Firestore rules edits could silently expose admin collections or allow client writes without CI catching it; lack of Flutter Crashlytics reduces visibility into the `>= 99.5%` crash-free launch gate.
- **Concrete Fix:** Add a Firestore Emulator step in `.github/workflows/ci.yml` executing `npm run test:rules`; either integrate consent-gated, PII-free `firebase_crashlytics` or explicitly scope crash telemetry to Google Play Vitals in `docs/07`, `docs/14`, and `docs/privacy-policy.md`.
- **Owner:** DevOps + Tech Lead.
- **Residual Risk:** Low.

---

### LOW Findings (Polish, Localization & Low-End GPU Hygiene)

#### RT-16 — Hardcoded English Flame Canvas Popups, Countdown Day Suffix & Score Separator
- **Severity:** **Low**
- **Evidence:**
  - `app/lib/game/kubosnap_game.dart:352,673,686,705`: Hardcodes `'NEW BEST!'`, `'STREAK ${scoreResult.newStreak}'`, `'COMBO x${scoreResult.combo}'`, and `'PERFECT!'` in English regardless of `locale == 'id'`.
  - `app/lib/ui/widgets/kubo_shell_widgets.dart:143,155`: Hardcodes `'${days}d '` (English `d`) and `','` thousands separator (Indonesian uses `.`).
  - `app/lib/ui/screens/league_screen.dart:173`: Reuses `l10n.dailyResetsIn` for the weekly season countdown; offline cache timestamps (`league_screen.dart:229`, `daily_screen.dart:235`) print UTC `HH:MM` without a timezone suffix.
- **Harm:** Noticeable localization seams for the primary Indonesian (`id-ID`) launch audience.
- **Concrete Fix:** Pass localized popup strings from `AppLocalizations` into `KuboSnapGame`; use `intl` `NumberFormat.decimalPattern(locale)` and explicit `WIB` / local timezone formatting.
- **Owner:** UI / L10n Engineer.
- **Residual Risk:** Negligible.

#### RT-17 — Render-Path `saveLayer` GPU Overhead & 1-Frame Drag Pointer Lag
- **Severity:** **Low**
- **Evidence:**
  - `app/lib/game/floating_text_pool.dart:33-65,202-215`: Calls `canvas.saveLayer(...)` per fading floating text popup (triggers offscreen render-target allocation on mobile GPUs) and allocates `Paint`/`TextStyle` on spawn.
  - `app/lib/game/kubosnap_game.dart:830-839`: Allocates a 20-element `List<double>` + `ColorFilter.matrix` and runs a full-viewport `canvas.saveLayer` every frame while game-over desaturated.
  - `app/lib/game/kubosnap_game.dart:441`: `onDragUpdate` passes `event.canvasStartPosition` instead of `event.canvasEndPosition` (1-frame pointer lag).
- **Harm:** Minor frame-time spikes on low-end 2GB Android GPUs during multi-clear popups or game-over overlay; slightly softer drag tracking.
- **Concrete Fix:** Modulate `TextStyle` alpha directly instead of `saveLayer`; cache the final game-over `ColorFilter` when `_gameOverDesatProgress == 1.0`; switch `onDragUpdate` to `event.canvasEndPosition`.
- **Owner:** Game Engine Engineer.
- **Residual Risk:** Low; verify with Flutter DevTools frame timing on a physical low-end Android device.

#### RT-18 — Pre-Release Legal Placeholders & Store-Readiness Checklist Drift
- **Severity:** **Low**
- **Evidence:**
  - `docs/privacy-policy.md:4,7,8` and `docs/terms-of-service.md:4,7,8,119` contain unfilled placeholders (`[RELEASE_DATE]`, `[DEVELOPER_LEGAL_ENTITY_NAME]`, `[REGISTERED_ADDRESS]`, `[GOVERNING_JURISDICTION]`) and unhosted inbox placeholders (`privacy@kubosnap.app`, `support@kubosnap.app`).
  - `docs/14-store-readiness.md:223,226,232,234,238` checks off items (`[x] Verified` / `[x] Code Ready`) contradicted by `RT-01`–`RT-05` and `RT-10`.
  - `docs/12-build-report.md:23-45` still contains `(Pending Phase ...)` stubs.
- **Harm:** Risk of publishing placeholder legal pages or signing off launch gates on stale assertions.
- **Concrete Fix:** Fill all entity/jurisdiction fields after legal counsel review, host live HTTPS endpoints, and re-audit `docs/14-store-readiness.md` checkboxes only after fixes are merged and verified.
- **Owner:** Producer / Compliance Lead.
- **Residual Risk:** Low.

---

## 4. Hostile Narrative Stress Tests (Prompt 12 Mandatory Questions)

### 4.1 *"If this game went viral for the wrong reason, what would the headline be?"*
> **"‘Ethical’ Puzzle Game KuboSnap Charges Players for Coins They Never Receive, Ignores ‘Delete My Data’ Requests, and Silently Turns Personalized Ads Back On After Restart"**
>
> *Why this headline is plausible TODAY against the current codebase:*
> 1. **Money taken, nothing delivered (`RT-02`):** A player buys a coin pack or Remove Ads via Google Play, gets charged, and sees *"Purchase is pending"* forever because no `verifyReceipt` backend exists — while `PlayBillingIapService` still completes consumables.
> 2. **Privacy betrayal (`RT-04`, `RT-05`, `RT-09`):** A privacy-conscious player taps *"Use Non-Personalized Ads"* on day 1, restarts the app on day 2, and packet inspection shows personalized ads quietly turned back on; they tap *"Privacy Policy"* or *"Terms of Service"* and get a 2-sentence blurb or Weekly League scoring rules; they tap *"Delete My Data"*, get told it succeeded, and their Firestore profile + display name remain live.
> 3. **Broken online & moderation (`RT-01`):** Players post viral screenshots of empty leaderboards, failed high-score uploads, and offensive display names that stay up forever because *"Report Player"* fails silently while telling the reporter *"Thank you for helping keep KuboSnap fair."*

### 4.2 *"What would a parent complain about?"*
1. **"My 10-year-old was never asked their age, tapped the big highlighted 'Allow Personalized Ads' button, and was put on a public leaderboard with strangers' display names — even though your Privacy Policy promised under-13 kids wouldn't get personalized ads or global leaderboards."** (`RT-03`, `RT-05`)
2. **"My kid bought a 500-coin pack on my Google Play account, my card was charged, the coins never arrived, and pressing 'Restore Purchases' said 'Purchases restored' with nothing added."** (`RT-02`, `RT-13`)
3. **"I blocked an inappropriate player name on my child's tablet and reported it — the app told me the report went through, then after restarting the game the same name was back on the screen."** (`RT-01`, `RT-12`)
4. **"I tried to read your Privacy Policy and Terms of Service inside Settings before letting my child play, and 'Terms of Service' just showed a paragraph about Weekly League points."** (`RT-09`)

*(Credit where due: parents will NOT find loot boxes, gacha, mid-game forced ads, chat/DMs, fake countdown urgency, or escalating continue paywalls — the core design genuinely honors R2/S3/S4/S5.)*

---

## 5. Explicit Go / No-Go Recommendation

### Initial Pre-Remediation Snapshot (Wave 4 Baseline):
- Was **NO-GO for Production / Online Soft Launch** due to Gate A (`RT-01`–`RT-10` and `flutter_a11y_agent` `C1`–`C2`, `H1`–`H4`).

### Updated Verdict After Wave 4.5 Remediation & Re-Verification:
- **GO for Internal & Closed Testing Track (Gate A Cleared — 0 Open Critical/High Code Findings)**
- **PENDING Gate B (External Infrastructure, Live Credentials, Signing, Legal Hosting & Physical Device QA) Before Google Play Public Production Launch**

### Gate A — Code & Architecture Blockers (RESOLVED & VERIFIED IN WAVE 4.5)
1. **`RT-01` (Critical) — RESOLVED:** `activateFirebaseAppCheck()` called in `app/lib/main.dart`, all 10 backend exports pinned to `region: 'asia-southeast2'`, 1:1 wire parity across `submitRun`/`getLeaderboard`/`setDisplayName`/`optOutLeaderboard`/`reportPlayer`, UI checks `reportPlayer` boolean before confirmation.
2. **`RT-02` (Critical) — RESOLVED:** Added fail-closed `verifyPlayPurchase` callable (`backend/functions/src/iap.ts`) with transactional `iap_receipts/{tokenHash}`, `autoConsume: false`, Android `consumePurchase` / non-consumable `completePurchase` gated strictly on server verification; `starter_pack` copy aligned (`RT-13`).
3. **`RT-03` (Critical) — RESOLVED:** Neutral `< 13` `AgeGateScreen` before Consent; `ageVerified`/`isChildAccount` persisted and dynamically propagated to `ConsentPort`, `AdPort` (`MaxAdContentRating.g` + `AgeRestrictedTreatment.child`), and `AnalyticsPort`; global/daily leaderboards & custom names locked out for under-13 users.
4. **`RT-04` (Critical) — RESOLVED:** Added `deleteUserData` callable (`backend/functions/src/deleteUserData.ts`) erasing `players/{uid}`, `entries`, `daily/*/entries`, `replays_private`, `pending_rewards`, scrubbing banned `players_private/{uid}`, and deleting Auth user; `AppController.deleteMyData()` verifies remote deletion, revokes analytics consent, clears local save, and resets state.
5. **`RT-05` (High) — RESOLVED:** Persisted `personalizedAdsAllowed`, fixed `UmpConsentService` fail-closed error handling & restart persistence, and equalized `ConsentScreen` button styling.
6. **`RT-06` (High) — RESOLVED:** Implemented true `FirestoreTxStore` bound to Firestore `tx` (`backend/functions/src/store.ts`) and `.limit(100)` bounded daily reads with atomic `entryCount`.
7. **`RT-07` (High) — RESOLVED:** CI passes all 3 `ADMOB_*_UNIT_ID` `--dart-define` secrets + `-PrequireReleaseConfig=true`; Gradle enables R8 (`isMinifyEnabled = true`, `isShrinkResources = true` + `proguard-rules.pro`) and rejects test App IDs / missing keystores when `-PrequireReleaseConfig=true` is set.
8. **`RT-08` (High) — RESOLVED:** `submitRun` validates replays synchronously across all ranks (`#11+` included) before mutating entries, preserving earlier valid personal bests on cheat rejection; `finalizeSeasonCohort` applies `enforcePacerTopCaps` identically to `getLeaderboard` and stores claimable rewards consumed by `claimPendingSeasonRewards`.
9. **`RT-09` & `RT-10` (High) — RESOLVED:** Full scrollable Privacy Policy & Terms of Service summaries + HTTPS URLs, `showLicensePage`, and About/Support ID added to Settings; persisted `sessionCount` feeds `evaluateInterstitial`; `RemoteConfigKeys.leaderboardEnabled` enforced live.
10. **`RT-12`–`RT-17` & Accessibility (`C1`–`C2`, `H1`–`H4`, `M1`–`M4`) — RESOLVED:** Fixed `flushOfflineQueue`, persisted `blockedUids` & bounded `offlineQueue` (20), added leetspeak normalization to `DisplayNameValidator` & `moderation.ts`, wrapped `_DailyRankTab` & Daily standings in `LeagueFailClosedGuard`, added `test:rules` emulator CI job, localized canvas popups (`gameComboLabel`, `gameStreakLabel`, `gamePerfectClearPopup`, `gameRescueCountdown`), switched drag updates to `event.canvasEndPosition`, eliminated `saveLayer` in `FloatingTextPool`, cached game-over `ColorFilter`, added tap & keyboard cursor gameplay (`C1`), modal `ExcludeSemantics`/`BlockSemantics`/`FocusScope` + engine pause (`C2`), invalid ghost crosshatch & Promotion/Safe/Demotion badges (`H1`), 21 localized shape descriptions + dedicated live region (`H2`), WCAG grid/ghost/bronze contrast (`H3`), and automated `meetsGuideline` tests across 12 screens in `en` & `id`.
11. **`RT-11` (Medium) — RESOLVED (`D-016`):** Daily Challenge seed salt migrated in lockstep to `'kubosnap-v1:'` across Dart core (`app/lib/core/tuning.dart`), Remote Config defaults (`app/lib/services/remote_config_service.dart`), and TypeScript backend (`backend/functions/src/replayValidator.ts`); `shared/golden_replays.json` regenerated and verified across Dart & TypeScript; legacy string scrubbed from `app/lib/core/leaderboard_models.dart`, `firestore.rules`, `app/web/index.html`, `app/web/manifest.json`, and all documentation (`README.md`, `docs/01`–`docs/14`); full studio KuboSnap brand asset suite packaged in `docs/assets/`, Android adaptive icons, native `#0D1526` splash, Web PWA, and in-app UI. Only the root legacy archive `Blockcrush.zip` is preserved per Phase 0.2 instruction.

### Gate B — External Deployment, Signing, Legal & Play Console Blockers (Non-Code — Remaining Before Public Release)
1. **Firebase Production Provisioning:** Configure `FIREBASE_TOKEN` / GCP project, deploy `firestore.rules`, `firestore.indexes.json`, and Cloud Functions (`asia-southeast2`), upload `google-services.json` via CI secret, and enable Play Integrity in Firebase App Check.
2. **AdMob & UMP Live Credentials:** Create production AdMob App ID, Banner/Interstitial/Rewarded Unit IDs, configure live Google UMP GDPR/CCPA messaging form, and block sensitive ad categories in AdMob Console.
3. **Google Play Console IAP & Billing Setup:** Create all 9 SKUs (`remove_ads`, `remove_ads_bundle`, `coins_500`, `coins_1500`, `coins_4000`, `theme_sunset`, `theme_neon`, `theme_bundle`, `starter_pack`), grant Cloud Functions service account `androidpublisher` permission (`GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`), and test via Play License Testers.
4. **Release Keystore & Signing:** Generate upload keystore and populate GitHub Secrets (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`, `ADMOB_*`).
5. **Legal & Brand Sign-Off (`RT-18`):** Complete formal trademark clearance for `KuboSnap` (DJKI/USPTO/EUIPO), replace legal entity/address/date placeholders in `docs/privacy-policy.md` and `docs/terms-of-service.md` after counsel review, host them at live HTTPS URLs (`https://kubosnap.app/privacy`, `https://kubosnap.app/terms`), and activate monitored `privacy@` / `support@` inboxes.
6. **Physical Device & Closed Track QA:** Benchmark 60fps & memory on a physical low-end Android device (API 26–30, 2–3GB RAM), capture 8 real-build screenshots (with `Pacer` badges intact) + 30s promo video, and clear Soft Launch gates (`>= 99.5%` crash-free, `D1 >= 35%`, `D7 >= 15%`, rating `>= 4.3`, `0` policy strikes).

---

## 6. Post-Audit Remediation & Re-Verification Summary (Wave 4.5 & `D-016`)

| Verification Command / Check | Result After Fixes | Scope Covered |
|---|---|---|
| `dart format --output=none --set-exit-if-changed lib/ test/` | **PASS** (`70` files checked, `0` changed) | All Dart source & test files |
| `flutter analyze` | **PASS** (`No issues found!`) | Full `app/` Flutter/Dart codebase |
| `flutter test --coverage --reporter compact` | **PASS** (`108/108` passed; `73.25%` total, `89.24%` `lib/core`, `93.26%` `lib/game`) | Core determinism/property, services, security/wire contracts, Flame engine, UI, EN+ID `1.5x` @ `320dp`, `meetsGuideline` a11y |
| `npm run build && npm test` (`backend/functions`) | **PASS** (`5` files, `36/36` Vitest tests passed) | IAP fail-closed verification, erasure, replay parity, moderation/leetspeak, pacer caps, transactions, season rollover/claim |
| `firebase emulators:exec --only firestore --project kubosnap-rules-test "npm --prefix backend/functions run test:rules"` | **PASS** (`4/4` live Firestore Emulator tests passed + explicit `iap_receipts/{tokenHash}` lockdown verified) | Auth-only public reads, zero direct client writes, admin collection lockdown |
| Chrome DevTools Web Release Walkthrough (`390x844`) | **PASS** (`0` console errors; screenshots & `[200]` KuboSnap logo/icon loads verified) | Age Gate -> Equal Consent -> FTUE -> Home (with KuboSnap emblem) -> Game -> League (visible `Pacer` + `Promosi` badges) -> Shop -> Settings |
| Web & Android Release Builds (`flutter build web --release`, `apk --debug`, `appbundle --release`) | **PASS** (`main.dart.js` `3.7M`, `app-debug.apk` `203M`, `app-release.aab` `69.5MB` / `67M`, `unzip -tq` clean) | Portrait lock, `minSdk 26`, `targetSdk 35`, `com.kubosnap.app`, adaptive icons + dark splash + R8 shrinking (`gradle.properties` `-Xmx3072m`) |
| Security & IP Hygiene Scan (`rg`) | **PASS** (`0` secret leaks, `0` `"Block Blast"` / `"Block Crush"` hits, `0` active legacy brand/salt hits post-`D-016`, `0` `package:flutter` in `lib/core`) | Entire `app/`, `backend/functions/src/`, `firestore.rules`, `shared/`, `README.md`, `docs/` |

