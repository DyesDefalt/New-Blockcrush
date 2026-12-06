# Build Report — KuboSnap (`com.kubosnap.app`)

## Environment
- **OS:** Linux Ubuntu 24.04.5 LTS (`6.18.65 #1-NixOS SMP PREEMPT_DYNAMIC x86_64`)
- **Flutter:** `3.50.0` (channel stable, revision `ab2912035e`)
- **Dart:** `3.14.0` (DevTools `2.61.0`)
- **Game Engine:** Flame `1.38.2` (`D-013`)
- **Java / JDK:** OpenJDK `21.0.13.0.3`
- **Android SDK:** `/opt/android-sdk` (`compileSdk 36`, `targetSdk 35`, `minSdk 26`; `build-tools/36.0.0`; all Android licenses accepted)
- **Web Browser:** Google Chrome `158.0.8127.36` (`/usr/bin/google-chrome`)
- **Node.js:** `v22.23.5` (`TypeScript` + `Vitest 3.2.7`)
- **Physical Device:** None attached in container environment (Chrome Web + Linux VM headless/widget/emulator tests executed)
- **Firebase CLI:** `npx -y firebase-tools@latest` (local Firestore Emulator Suite executed; `FIREBASE_TOKEN` unset so live project deployment is deferred to Gate B)

## Repo changes
- **Branch strategy:** Feature branches merged via `--no-ff` into `feat/flutter-flame-mvp` targeting `main`:
  - `feat/phase1-plan-scaffold` (`7ab7697`) — moved `01`–`10` docs into [`docs/`](.), preserved `README.md` and `Blockcrush.zip` at root, added `.gitignore`, [`11-implementation-plan.md`](11-implementation-plan.md), [`12-build-report.md`](12-build-report.md), recorded `D-013`–`D-015` in [`README.md`](../README.md), scaffolded `app/`.
  - `feat/phase2-core`, `feat/phase6-backend`, `feat/assets-audio`, `feat/phase9-store` (`baa5a84`) — pure-Dart core engine, Cloud Functions TypeScript backend + Firestore rules/indexes, procedural SFX/brand assets, store readiness + legal drafts.
  - `feat/phase4-5-services`, `feat/phase3-flame-game`, `feat/phase8-l10n-ci` (`3a0afbe`) — service ports/implementations, Flame scene/pools/themes, 240-key `en`/`id` ARB localization, Android manifest/Gradle, GitHub Actions CI.
  - `feat/phase3-ui-shell` (`6d43ace`) — Flutter UI shell, FTUE, Accessibility & QuickA11ySheet.
  - `feat/phase7-10-qa-build-reports` — Wave 4.5 Gate A remediation closing all Critical/High QA (`RT-01`–`RT-10` + `RT-12`–`RT-17`) and Accessibility (`C1`–`C2`, `H1`–`H4`, `M1`–`M4`) findings across backend (`verifyPlayPurchase`, `deleteUserData`, `claimPendingSeasonRewards`, `asia-southeast2`, real `FirestoreTxStore`, bounded daily reads, unconditional replay validation, leetspeak defense), services (`activateFirebaseAppCheck`, `autoConsume: false` server-gated Play Billing, fail-closed UMP consent + NPA persistence, persisted `sessionCount` & `blockedUids`/`offlineQueue`), `298`-key EN/ID localization, Android R8 + CI release guards, `AgeGateScreen`, keyboard/tap gameplay, modal focus/pause isolation, finalized [`13-qa-report.md`](13-qa-report.md), [`14-store-readiness.md`](14-store-readiness.md), and this report.
  - `feat/superpowers-qc-staging` — Superpowers QC audit & remediation (`5` Critical + `8` Important fixes: web autoplay audio recovery, live Firestore `reportPlayer` undefined-field fix, non-consumable `starter_pack`/IAP restore flow, `RewardService.rolloverDailyCounters()`, R2/S3 static rescue countdown removal, `308`-key EN/ID ARBs, `finalizeSeason` weekly cron & Daily `#101+` lookup, honest Web Preview notices), Cloudflare Pages Staging deployment (https://kubosnap-staging.pages.dev/), Chrome DevTools QC (`0` console errors, Lighthouse Mobile `100` A11y / `100` SEO / `CLS 0.00`), Browser Use human UI/UX playtesting (`9/9` flows passed), and [`15-qc-and-staging-report.md`](15-qc-and-staging-report.md).
- **Link verification:** Verified `0` broken relative links across `README.md` and `docs/*.md` (including `docs/assets/` brand links).
- **Core isolation:** `rg -n "package:flutter" app/lib/core` -> `0` matches.

## Architecture
- **`app/lib/core/` (Pure Dart — 0 Flutter imports):** 16 deterministic modules (`bitmask64.dart`, `board.dart`, `piece_catalog.dart`, `rng.dart`, `generator.dart`, `scoring.dart`, `run_state.dart`, `replay.dart`, `economy.dart`, `interstitial_policy.dart`, `pacer.dart`, `leaderboard_models.dart`, `save_data.dart`, `service_ports.dart`, `tuning.dart`, plus barrel exports).
- **`app/lib/game/` (Flame 1.38.2 Engine Scene):** [`kubosnap_game.dart`](../app/lib/game/kubosnap_game.dart), [`particle_pool.dart`](../app/lib/game/particle_pool.dart), [`floating_text_pool.dart`](../app/lib/game/floating_text_pool.dart), [`theme_palette.dart`](../app/lib/game/theme_palette.dart) (`classic`, `sunset`, `neon`, `monochrome` + colorblind glyphs/contrast).
- **`app/lib/services/` (Platform Adapters):** Firebase Auth/Firestore/Functions (`asia-southeast2`), App Check (`AndroidPlayIntegrityProvider` / `AndroidDebugProvider` / `WebDebugProvider`), AdMob + UMP (`AdMobAdService`, `UmpConsentService`), Play Billing (`PlayBillingIapService` + server `verifyPlayPurchase`), PII-free `BufferedAnalyticsService`, `RemoteConfigService`, atomic `.json`/`.bak` `JsonSaveService` & safe `WebSaveService`, gesture-resilient `AudioService`, `HapticService`.
- **`app/lib/ui/` (Flutter Responsive Shell):** `AgeGateScreen`, `ConsentScreen`, `SplashScreen`, `FtueOverlay`, `HomeScreen`, `GameScreen`, `PauseOverlay`, `ResultScreen`, `DailyScreen`, `LeagueScreen`, `ShopScreen`, `SettingsScreen`, `PacerBadge`, `QuickA11ySheet`, backed by `AppController` and `308`-key EN/ID ARBs.
- **`backend/functions/` (Node 22 / TypeScript):** 10 Firebase v2 exports pinned to `asia-southeast2` (`submitRun`, `getLeaderboard`, `finalizeSeason` + Monday `00:05 WIB` schedule, `claimPendingSeasonRewards`, `seedPacers`, `setDisplayName`, `optOutLeaderboard`, `reportPlayer`, `verifyPlayPurchase`, `deleteUserData`), `firestore.rules` (authored by `firestore-rules-author`), and `firestore.indexes.json`.

## Core correctness
- **Bitboard & Intersection Clearing:** 8×8 grid stored as unsigned-safe `BitMask64` hi/lo pair + 64-entry `Uint8List` color array; full row/column intersections count shared cells once.
- **Catalog & Generator (`docs/01` §3.3):** 21 piece archetypes with 4-rotation deduplication and data-driven A/B/C tier interpolation (`0 -> 2500 -> 10000`), anti-triple-duplicate rejection, placeability verification (max 20 draws + deterministic smallest-piece fallback), and Classic soft pity (`6/5` after 4 no-clear placements, capped at 3 consecutive triggers).
- **Scoring & Determinism (`docs/01` §3.5 / §3.6):** Exact formula (`10 * cells * comboMult * streakMult + 300 perfect bonus`, half away from zero, 64-bit safe), `xorshift64*` PRNG, and UTC+7 daily seed `SHA256("kubosnap-v1:" + YYYY-MM-DD)` (`D-016`).
- **Verified Metrics:**
  - `flutter test test/core/` + full suite: `1,000`-run determinism equality passes; `10,000`-tray property test has `0%` dead trays & `0%` triple duplicates; all `7` cross-language vectors in [`shared/golden_replays.json`](../shared/golden_replays.json) match in both Dart and TypeScript.
  - `dart run --packages=app/.dart_tool/package_config.json tools/simulate_balance.dart`: `1,000` simulated Classic runs averaged `65.86` placements with `0.0000%` dead trays across `22,352` trays.

## Game feel
- **Input & Accessibility Parity (`C1`, `M2`):** Drag-and-drop applies an exact `48.0dp` vertical lift offset with valid/invalid ghost snapping and clean cancel-on-release-outside (`event.canvasEndPosition`), alongside full tap-to-select/tap-to-place (`TapCallbacks`) and keyboard cursor controls (`Arrow` / `1-3` / `Tab` / `Enter` / `Escape`) playable through FTUE and Classic.
- **Juice & Pooling (`RT-17`):** Pre-allocated `ParticlePool` hard-capped at `120` particles, `16`-slot `FloatingTextPool` without `saveLayer` alpha allocations, cached terminal game-over `ColorFilter`, `<= 3 Hz` flash cooldown (`>= 334ms`), and 13 original procedural WAV SFX generated via [`tools/generate_audio.py`](../tools/generate_audio.py).
- **Reduced Motion & Colorblind:** Syncs both user setting and OS `MediaQuery.disableAnimationsOf(context)`; disables screen shake, particles, and slow-mo while retaining score/popup clarity; pairs Okabe-Ito high-contrast hues with 6 geometric block glyphs, `X`/dashed invalid ghost outlines (`H1`), and `>= 3.0:1` grid line contrast (`H3`).
- **Live Staging Chrome DevTools & Browser Human Playtest (`390x844`):** Deployed to Cloudflare Pages (https://kubosnap-staging.pages.dev/, canonical https://f89451c9.kubosnap-staging.pages.dev); verified `0` console errors, `19/19` network assets loaded, Lighthouse Mobile `100` Accessibility / `100` SEO / `CLS 0.00`, and `9/9` human UI/UX playtest journeys passed (see [`15-qc-and-staging-report.md`](15-qc-and-staging-report.md)).

## Monetization
- **Policy Enforcement:** `InterstitialPolicy` enforces all 11 gates (`>= 3` FTUE runs ad-free, Daily Challenge ad-free, `180s` cooldown, `2/session`, `6/day`, `90s` post-rewarded cooldown, `24h` post-IAP cooldown, Remote Config kill switch, persisted `sessionCount`, Consent/Remove Ads guards).
- **Consent & Age Protection (`RT-03`, `RT-05`):** Neutral birth-year `AgeGateScreen` precedes `ConsentScreen`; buttons on `ConsentScreen` have identical visual prominence; under-13 users enforce `MaxAdContentRating.g`, `AgeRestrictedTreatment.child`, `nonPersonalizedAds: true`, zero behavioral analytics, and global leaderboard lockout; UMP failures and restarts fail closed preserving NPA opt-outs.
- **Honest IAP & Economy:** Play Billing `buyConsumable(..., autoConsume: false)` with fail-closed `verifyPlayPurchase` server verification (`iap_receipts/{tokenHash}`) prior to consumption/completion; Remove Ads removes only forced ads while leaving rewarded Rescue (`Watch Ad` OR `250 Coins`) optional; starter pack & restore flows accurately report real item descriptions and restored counts; monochrome/high-contrast themes are free.

## Leaderboard
- **Anti-Cheat & Atomicity (`RT-01`, `RT-04`, `RT-06`, `RT-08`):** Direct Firestore client writes are denied in `firestore.rules` (verified live on Emulator Suite); `submitRun` (`asia-southeast2`, App Check enforced) validates deterministic replays synchronously across all entries without overwriting prior valid personal bests on cheat rejection, using real transactional `FirestoreTxStore` writes and `.limit(100)` bounded daily reads.
- **Labeled Pacers (`R3`):** Hard-coded [`PacerBadge`](../app/lib/ui/widgets/pacer_badge.dart) displays bot icon + `"Pacer"` label (`LeagueFailClosedGuard` fails closed on mislabeled bots on both Weekly & Daily tabs); Pacers never win prizes (`finalizeSeason` enforces `enforcePacerTopCaps` and grants coins/badges only to real players via idempotent `claimPendingSeasonRewards`), never appear in Friends tab, and respect `max 1 in top 3` / `max 3 in top 10`.
- **User Rights:** In-app `deleteUserData` erases Firestore profile, weekly/daily entries, private replays, pending rewards, and Firebase Auth UID (retaining only anonymized/scrubbed ban hash if banned) before revoking local consent; leetspeak-normalized display name moderation, opt-out, persistent `blockedUids`, report error handling, and `leaderboard_enabled` kill switch are verified.

## Builds
| Target | Command | Output Path / URL | Status & Size |
|---|---|---|---|
| **Web Release & Staging** | `cd app && flutter build web --release` + Cloudflare Pages | `app/build/web/main.dart.js` · https://kubosnap-staging.pages.dev/ | **PASS** (`3.7M` `main.dart.js`, Wasm dry run clean, HTTP/2 `200`, `19/19` live assets verified) |
| **Android Debug APK** | `cd app && flutter build apk --debug` | `app/build/app/outputs/flutter-apk/app-debug.apk` | **PASS** (`203M`, Gradle `assembleDebug` `111.1s`, exit `0`; verified pre-QC on `2c75c59`) |
| **Android Release AAB** | `cd app && flutter build appbundle --release` | `app/build/app/outputs/bundle/release/app-release.aab` | **PASS** (`69.5MB` / `67M` `ls -lh`, R8 enabled, `unzip -tq` `0` errors; verified pre-QC on `2c75c59`; [`gradle.properties`](../app/android/gradle.properties) tuned `-Xmx3072m`, `workers.max=2`) |
| **Backend TypeScript** | `cd backend/functions && npm run build && npm run typecheck` | `backend/functions/lib/` | **PASS** (`tsc` exit `0`) |

## Test summary
| Check / Suite | Command | Result | Notes |
|---|---|---|---|
| **Dart Formatting** | `cd app && dart format --output=none --set-exit-if-changed lib/ test/` | **PASS** (`0` diffs) | All Dart `lib/` and `test/` files formatted |
| **Static Analysis** | `cd app && flutter analyze` | **PASS** (`0` issues) | Clean post-QC |
| **Flutter Test Suite** | `cd app && flutter test --reporter compact` | **PASS** (`137/137`) | Includes `qc_hardening_test.dart`, core determinism, security contracts, UI & A11y suites (pre-QC baseline coverage `73.25%` overall / `89.24%` Core / `93.26%` Game) |
| **Backend Unit & Parity** | `cd backend/functions && npm test` | **PASS** (`44/44`) | `5/5` Vitest files (`iapAndErasure`, `submitRun`, `pacerAndModeration`, `goldenReplays`, `leaderboardAndSeason`) |
| **Firestore Rules & Integration (Live)** | `npx -y firebase-tools@latest emulators:exec --only firestore --project kubosnap-rules-test "npm --prefix backend/functions run test:rules"` | **PASS** (`5/5`) | Auth reads, zero client writes, admin collections locked, live `reportPlayer`, cross-UID IAP restore, Daily `#101+` |
| **Chrome DevTools & Browser Human UX** | `chrome-devtools-plugin` + `browser` on https://kubosnap-staging.pages.dev/ | **PASS** (`9/9` flows) | `0` console errors, Lighthouse `100` A11y / `100` SEO, `CLS 0.00` (see [`15-qc-and-staging-report.md`](15-qc-and-staging-report.md)) |
| **A11y Guidelines (EN & ID)** | `accessibility_layout_test.dart` (`meetsGuideline`) | **PASS** | Tap target, labeled target, text contrast across 12 views @ `320x640` `1.5x` |

## Known issues
- **Residual Non-Code item tracked in [`13-qa-report.md`](13-qa-report.md):**
  - `RT-18` (legal entity placeholders `[RELEASE_DATE]`, `[DEVELOPER_LEGAL_ENTITY_NAME]`, `[REGISTERED_ADDRESS]`, and unhosted `privacy@`/`support@` inboxes in [`privacy-policy.md`](privacy-policy.md) and [`terms-of-service.md`](terms-of-service.md) pending counsel & domain setup).
- **Resolved (`D-016`):** `RT-11` is **RESOLVED** — daily seed salt migrated to `'kubosnap-v1:'` across Dart core, Remote Config, and TypeScript backend with `shared/golden_replays.json` regenerated in lockstep, studio KuboSnap brand asset suite packaged across `docs/assets/`, Android adaptive icons, native `#0D1526` splash, Web PWA, and in-app UI, and all documentation rebranded to `KuboSnap` (only root legacy archive `Blockcrush.zip` preserved per Phase 0.2 instruction).
- **Local Release Build Fallback:** Locally, running `flutter build appbundle --release` without `-PrequireReleaseConfig=true` signs with debug keys and default test AdMob manifest placeholder so CI/local compilation can be verified; production CI sets `-PrequireReleaseConfig=true` to fail hard on test AdMob IDs or missing keystore secrets.

## Blocked items
All code/engineering blockers (Gate A) are cleared. External deployment/store blockers (Gate B) require live operator credentials and hardware:
1. **Firebase Project & Secrets:** Supply `FIREBASE_TOKEN` / Firebase project ID, upload `google-services.json`, deploy `firestore.rules`, `firestore.indexes.json`, and `backend/functions` (`asia-southeast2`), and enable Play Integrity in Firebase App Check.
2. **AdMob & UMP Console IDs:** Provision live AdMob App ID, Banner/Interstitial/Rewarded Unit IDs, and GDPR/CCPA UMP form; populate CI secrets `ADMOB_APP_ID`, `ADMOB_BANNER_UNIT_ID`, `ADMOB_INTERSTITIAL_UNIT_ID`, `ADMOB_REWARDED_UNIT_ID`.
3. **Google Play Console IAP & Signing:** Create the 9 SKUs (`remove_ads`, `remove_ads_bundle`, `coins_500`, `coins_1500`, `coins_4000`, `theme_sunset`, `theme_neon`, `theme_bundle`, `starter_pack`), set `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, generate release upload keystore (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`).
4. **Legal Hosting & Trademark Clearance:** Finalize `KuboSnap` trademark clearance, host live Privacy Policy & Terms URLs (`https://kubosnap.app/privacy`, `https://kubosnap.app/terms`), activate monitored `privacy@` / `support@` emails.
5. **Physical Device Benchmarks & Closed Track QA:** Measure frame times and RSS memory on a physical API 26–30 Android device and run the 20–50 tester closed track before production promotion.

## Policy and ethics self-audit
| Rule | Description | Status | Evidence |
|---|---|---|---|
| **R1** | Original IP; zero "Block Blast" / "Block Crush" in code, metadata, or marketing | **Compliant** | `KuboSnap` (`com.kubosnap.app`); original code, procedural WAV audio & studio KuboSnap brand PNGs (`docs/09` §14); `rg` confirmed `0` active trademark/legacy hits |
| **R2** | No dark patterns (no fake urgency, scarcity, forced mid-run ads, gacha, loot boxes, P2W, streak hostage) | **Compliant** | Verified across core economy, 11-gate `InterstitialPolicy`, Grace Token streak, equal `ConsentScreen` buttons, honest Shop copy |
| **R3** | Labeled bots only ("Pacer" + bot icon, hard-coded) | **Compliant** | Hard-coded `PacerBadge`, Weekly + Daily `LeagueFailClosedGuard`, max 1 top-3 / max 3 top-10 caps, `0` rewards, no Friends tab/DM |
| **R4** | No paid rank; server-validated scores | **Compliant** | Server-only Firestore writes (`rules.test.ts` 4/4 pass), unconditional `ReplayValidator`, `submitRun` preserves valid bests on cheat rejection |
| **R5** | Privacy (minimal data, no PII analytics, consent before ads, opt-out & deletion, GDPR/CCPA/UU PDP/COPPA) | **Compliant** | Neutral `<13` Age Gate, fail-closed UMP + persisted NPA, PII scrubber, child analytics block, server `deleteUserData` + Auth erasure |
| **R6** | Platform compliance (Google Play Ads, Families, Payments, User Data) | **Compliant (Code)** | Play Billing `autoConsume: false` + server `verifyPlayPurchase`, `MaxAdContentRating.g`, `AgeRestrictedTreatment.child`, Play Data Safety table |
| **R7** | Accessibility (colorblind + shapes, reduced motion, separate toggles, `>=48dp`, `>=4.5:1`, `<=3Hz`, screen reader) | **Compliant** | Okabe-Ito + 6 shapes, `X` invalid ghosts, `MediaQuery.disableAnimationsOf`, `<=3Hz` flash cooldown, tap+keyboard play, `meetsGuideline` EN/ID pass |
| **R8** | Verify, don't guess (official docs / installed SDK sources) | **Compliant** | Package APIs verified against Context7 and resolved `app/.dart_tool/package_config.json` / `.pub-cache` sources (`D-013`, `D-014`, `D-015`) |
| **R9** | No fabrication (real outputs only) | **Compliant** | Only verified command results, test counts, coverage, Chrome DevTools checks, and exact Gate B blockers reported |
| **R10** | Untrusted content treated as data | **Compliant** | Store/policy text parsed strictly as data; display names filtered with leetspeak normalization |
| **R11** | No secrets in repo | **Compliant** | `.gitignore` blocks keys/envs/`google-services.json`; `rg` verified zero committed API keys/private keys; secrets injected via CI/runtime |
| **R12** | Smallest shippable implementation | **Compliant** | Scoped strictly to MVP (`docs/07` §1); modular pure-Dart core + clean ports |
| **R13** | No plagiarism; license-compatible packages logged in `docs/09` | **Compliant** | All MIT/BSD/Apache dependencies verified and recorded in [`09-brand-naming-and-legal.md`](09-brand-naming-and-legal.md) §14 + `showLicensePage` |
| **R14** | Ethics Gate (`>=4` Ethics, `>=4` Policy) | **Compliant** | Verified on all meta, monetization, Pacer, and UI flows |
| **R15** | Stop conditions respected | **Compliant** | Gate 0/Gate 1 approved; external Gate B actions documented rather than bypassed or fabricated |
