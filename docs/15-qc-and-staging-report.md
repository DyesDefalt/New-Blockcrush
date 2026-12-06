# Superpowers QC, Cloudflare Pages Staging & Browser Human UI/UX Report — KuboSnap (`com.kubosnap.app`)

> **Verdict:** **PASS — Staging Live & Ready for User Playtesting / Closed Track**
> **Live Staging URL:** https://kubosnap-staging.pages.dev/
> **Canonical Immutable Deployment:** https://f89451c9.kubosnap-staging.pages.dev
> **Target Branch / PR:** `feat/flutter-flame-mvp` ([PR #1](https://github.com/DyesDefalt/New-Blockcrush/pull/1))

---

## 1. Live Staging Deployment (Cloudflare Pages)

| Attribute | Verified Value |
|---|---|
| **Hosting Platform** | Cloudflare Pages (`kubosnap-staging`, account `e3e4dcc207a6d1988593fc16c929184a`) |
| **Primary Staging URL** | https://kubosnap-staging.pages.dev/ |
| **Canonical Deployment URL** | https://f89451c9.kubosnap-staging.pages.dev |
| **Build Artifact** | `app/build/web/` (`cd app && flutter build web --release`, `main.dart.js` `3.7M`, `flutter_bootstrap.js` `14K`, Wasm dry run clean) |
| **HTTP Status** | HTTP/2 `200 OK` |
| **Security & Cache Headers** | [`app/web/_headers`](../app/web/_headers) (`X-Content-Type-Options: nosniff`, `X-Frame-Options: SAMEORIGIN`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy: camera=(), microphone=(), geolocation=()`, `no-cache` for entry manifests, `max-age=86400` for `/assets/*` & `/icons/*`) |
| **SPA Routing & Crawlers** | [`app/web/_redirects`](../app/web/_redirects) (`/* /index.html 200`) + [`app/web/robots.txt`](../app/web/robots.txt) |
| **Web Preview Honesty Guard (`R2`/`R6`)** | Non-production web demo mode explicitly displays a transparent *"Web Preview · Simulated ads & demo billing (no real charges)"* banner (`webStagingDemoBanner` / `shopWebDemoNotice`); `FakeIapService` fails closed (`available: false`) on non-web builds |

> Note: Vercel MCP lazy deployment tools (`list_projects` / `create_deployment`) were disabled in this session's tool policy; deployment was executed cleanly on the authenticated Cloudflare Pages connector with zero auth wall so testers can open and play immediately.

---

## 2. Superpowers QC (`verification-before-completion` & `requesting-code-review`)

Following the installed Superpowers plugin workflows (`verification-before-completion` and `requesting-code-review`), an independent verification pass and senior code review audit were run against commit `2c75c59`. The review surfaced **5 Critical**, **8 Important**, and **6 Minor** production/web/UX issues. All 5 Critical and all 8 Important findings were fixed, regression-tested, and re-verified on a clean build.

### 2.1 Critical Findings Resolved (5/5)

| # | Severity | Finding | Resolution & Files |
|---|---|---|---|
| **C1** | Critical | **Web Autoplay Audio Brick:** `AudioService` permanently set `_backendAvailable = false` when browsers threw `NotAllowedError` before the first user gesture, muting audio for the entire session. | [`app/lib/services/audio_service.dart`](../app/lib/services/audio_service.dart) — never disables backend on playback exceptions, defers Web BGM until user gesture, upgraded to a 4-player round-robin SFX pool. |
| **C2** | Critical | **`reportPlayer` Live Firestore HTTP 500:** Writing `details: undefined` into Firestore `reports` caused live Firestore SDK failures (masked in in-memory unit tests); Firestore player reads omitted `uid: snap.id`. | [`backend/functions/src/moderation.ts`](../backend/functions/src/moderation.ts), [`backend/functions/src/store.ts`](../backend/functions/src/store.ts) — conditionally spreads `details` only when non-empty; hydrates `uid: snap.id`; covered by live Firestore Emulator test. |
| **C3** | Critical | **Android IAP Restore & `starter_pack` Misclassification:** `starter_pack` was in `androidConsumeAfterVerifySkus`, breaking reinstall restoration; server rejected legitimate non-consumable restores across reinstalls; `restorePurchases()` resolved before in-flight server verifications settled. | [`app/lib/services/iap_service.dart`](../app/lib/services/iap_service.dart), [`backend/functions/src/iap.ts`](../backend/functions/src/iap.ts), [`app/lib/ui/app_controller.dart`](../app/lib/ui/app_controller.dart) — separates non-consumables (cross-UID restore allowed with `alreadyClaimed: true`) from consumables (`consumptionState === 0`, replay rejected with `already-exists`); awaits `_inFlightVerifications`; restores permanent entitlements without duplicating one-time coins. |
| **C4** | Critical | **Daily Gift Day-2 Lockout:** Daily counters only rolled over on app start, blocking Day 2 claims/caps in long-lived sessions across midnight WIB. | [`app/lib/core/economy.dart`](../app/lib/core/economy.dart), [`app/lib/ui/app_controller.dart`](../app/lib/ui/app_controller.dart) — added `RewardService.rolloverDailyCounters()` and invoked it before cap checks and rewarded ad triggers (`claimDailyGift`, `claimDoubleCoins`, `rescueWithAd`). |
| **C5** | Critical | **R2/S3 Fake Urgency Countdown:** `ResultScreen` displayed a static frozen `"10s left"` rescue countdown pill (`gameRescueCountdown(10)`). | [`app/lib/ui/screens/result_screen.dart`](../app/lib/ui/screens/result_screen.dart) — removed static countdown pill completely so Rescue remains calm, honest, and pressure-free. |

### 2.2 Important & Minor Hardening Resolved (8/8 Important + Minor)

1. **Keyboard Focus & Navigation Parity:** Added `autofocus: true` on [`GameScreen`](../app/lib/ui/screens/game_screen.dart) board `FocusNode`; wired Android system Back handling via `PopScope` in [`app/lib/main.dart`](../app/lib/main.dart).
2. **Daily Scored Run Fairness:** Disabled mid-run Restart in `GameMode.dailyScored`, prevented 0-move `quitGame()` from burning the daily attempt, and added explicit confirmation copy in [`pause_overlay.dart`](../app/lib/ui/screens/pause_overlay.dart).
3. **Leaderboard Integrity & Filtering:** Checked server `ok` on `setOptOut`/`setDisplayName`, applied persistent `blockedUids` filtering and `PacerBadge` rendering in [`DailyScreen`](../app/lib/ui/screens/daily_screen.dart) and [`HomeScreen`](../app/lib/ui/screens/home_screen.dart), and added `forceRefresh` cache bypass.
4. **Remote Config Economic Consistency:** Passed Remote Config `rescueCoinCost` into `spendRescueCoins` and enforced `rewardedDailyCap` before showing rewarded ads.
5. **Privacy, Age Gate & Web Storage Safety:** Disposed cached ads on consent revocation (`AdMobAdService`), added `ConsentPort.resetConsent()`, caught Web `localStorage` quota/private-mode errors in [`save_service_web.dart`](../app/lib/services/save_service_web.dart), kept [`AgeGateScreen`](../app/lib/ui/screens/age_gate_screen.dart) neutral pre-submit with conservative `<= 13` boundary, fixed Settings → Consent back routing, and enabled under-13 local data deletion.
6. **Backend Season Cron & Validation:** Wired `finalizeSeason` Monday `00:05 WIB` schedule, filtered `leaderboardOptOut` players, persisted badges/particles/tier in `claimPendingSeasonRewardsDetailed`, moved `players_private` reads inside transactions, enforced `placements.length <= 5000`, and fixed Daily `#101+` self-rank lookup.
7. **Honest Web Demo & Fail-Closed Production IAP:** Scoped `FakeIapService(available: kIsWeb)` with transparent Web Preview notices and 10 new EN/ID ARB keys (`308` keys total).
8. **Cross-Platform & Build Hygiene:** `dart2js`-safe UUID (`1 << 16`), `android:roundIcon`, `firebase.json` hosting config, `tools/simulate_balance.dart` `--packages` command doc, live 1s League countdown timer, Support ID & legal URL clipboard copy actions, and async busy guards.

### 2.3 Fresh Post-Fix Automated Verification (`186/186` Tests Passing)

| Suite / Check | Exact Command | Verified Result |
|---|---|---|
| **Dart Formatting** | `cd app && dart format --output=none --set-exit-if-changed lib/ test/` | **PASS** (`0` diffs) |
| **Flutter Static Analysis** | `cd app && flutter analyze` | **PASS** (`0` issues) |
| **Flutter Unit / Widget / Service / A11y Tests** | `cd app && flutter test --reporter compact` | **PASS** (`137/137`, up from `108`) |
| **Backend TypeScript Build + Typecheck + Vitest** | `cd backend/functions && npm run build && npm run typecheck && npm test` | **PASS** (`5/5` files, `44/44` tests, up from `36`) |
| **Live Firestore Emulator Rules & Integration** | `npx -y firebase-tools@latest emulators:exec --only firestore --project kubosnap-rules-test "npm --prefix backend/functions run test:rules"` | **PASS** (`5/5`, incl. live `reportPlayer`, cross-UID IAP restore, Daily `#101+`) |
| **Balance Simulator (1,000 runs)** | `dart run --packages=app/.dart_tool/package_config.json tools/simulate_balance.dart` | **PASS** (`0.0000%` dead trays) |
| **Web Production Bundle** | `cd app && flutter build web --release` | **PASS** (`main.dart.js` `3.7M`, Wasm dry run clean) |

---

## 3. Chrome DevTools QC (Live Cloudflare Pages Staging — `390×844` Mobile)

Inspected directly on `https://kubosnap-staging.pages.dev/` using the `chrome-devtools-plugin` MCP server at mobile viewport `390×844`:

| Audit Category | Verified Result | Details |
|---|---|---|
| **Console Messages** | **0 errors** | Clean Flutter CanvasKit/Web boot, zero uncaught exceptions, zero Web autoplay fatal errors |
| **Network Requests** | **19/19 succeeded (`200`/`206`/`304`)** | All core assets verified live (`index.html`, `flutter_bootstrap.js`, `main.dart.js`, `manifest.json`, `favicon.png`, `kubosnap_logo_mark.png`, `bgm_base.wav`, `bgm_intense.wav`) |
| **Lighthouse Mobile — Accessibility** | **`100 / 100`** | Full pass |
| **Lighthouse Mobile — SEO** | **`100 / 100`** | Full pass (`robots.txt`, meta description, crawlable HTML) |
| **Lighthouse Mobile — Best Practices** | **`81 / 100`** | `43` passed / `2` failed: only non-passing items are headless Chrome's own SwiftShader software-WebGL deprecation warning (`deprecations`) and optional `llms-txt` check (Agentic Browsing `67/100`) |
| **Performance Trace — Layout Stability** | **CLS `0.00`** | Zero cumulative layout shift during load and initial interactive frame |

---

## 4. Browser Use Human UI/UX Testing (`9/9` Core Flows PASSED)

Executed end-to-end interactive human-like UI/UX playtesting on the live Staging URL via the `browser` subagent (`e40524823a81a4bdb310f91775b1fd82`).

- **Host-Verified Origin (`BROWSER_HOST_FACTS`):** `https://kubosnap-staging.pages.dev` (`blocked_origins: none`)
- **Visual Evidence Verified:** Post-reload English Home screen (`final_step_116.png`) showing KuboSnap emblem, `125 Coins`, `Best Score 80`, `#1 Pacer-35 [Bot] Pacer 22,992`, and the honest Web Preview banner.

| # | Human User Journey Tested | Verdict | Verified Behavior |
|---|---|---|---|
| **1** | **Age Gate (`AgeGateScreen`)** | **PASS** | Neutral birth-year input, no leading pre-selection, clean advance for adult age (`1995`). |
| **2** | **Equal Consent & Privacy Policy (`ConsentScreen`)** | **PASS** | Equal visual weight for Personalized vs Non-Personalized Ads, Privacy Policy viewer opens, Copy URL action works. |
| **3** | **3-Step Interactive FTUE (`FtueOverlay`)** | **PASS** | Guided board placements across Steps 1–3 including actual Row 0 clear and smooth transition into Home. |
| **4** | **Home, Daily Login & Daily Gift** | **PASS** | Coins increment cleanly (`125 Coins` persisted), Daily Login streak dialog and Daily Gift reward flow work without soft-locks. |
| **5** | **Active Classic Gameplay & Mid-Game Accessibility** | **PASS** | Placed 4 pieces on the 8×8 grid, cleared Column 3 (`Best Score 80`), toggled Colorblind Symbols & Reduced Motion live mid-game without losing board state. |
| **6** | **League, Pacer Badges, Moderation & Opt-Out** | **PASS** | Visible `[Bot] Pacer` badges rendered, profanity/reserved filter rejected `Admin123`, accepted clean rename `KuboTester`, leaderboard Opt-Out toggle functional. |
| **7** | **Shop, Web Demo Notice & Free Themes** | **PASS** | Honest Web Demo notice visible, free high-contrast/monochrome themes unlockable, purchase dialog Cancel confirmation cleanly aborts without side effects. |
| **8** | **Settings, Live `ID ↔ EN` Switch & Legal** | **PASS** | Live locale toggle updates UI copy cleanly between Bahasa Indonesia and English; Terms of Service, Open-Source Licenses, and Copy Support ID work. |
| **9** | **Browser Reload Persistence** | **PASS** | Full page refresh preserves coins (`125`), best score (`80`), chosen language (`EN`), and onboarding completion (`Age Gate` / `Consent` / `FTUE` not re-shown). |

### 4.1 Non-Blocking Post-Staging UX Polish Backlog (Transparent Findings)

No Critical or Blocker UX bugs were found. The human playtest logged the following optional polish items for the next iteration (prior to public Play Store launch):

- **Medium (3 items):**
  1. *Edit Display Name validation error wrapping:* Long validation message truncates to 1 line on narrow viewports — add `errorMaxLines: 2` on the `InputDecoration`.
  2. *Daily Gift cap visibility:* Show remaining daily gift counter (e.g., `1/3`) directly on the button so the 3/day cap is visible before tapping.
  3. *Web Preview reload hydration for `FakeLeaderboardService`:* In-memory demo leaderboard resets player score row on browser reload instead of hydrating persisted `SaveData.bestScore` (live Firebase backend persists in Firestore).
- **Low (7 items):**
  - Increase primary cyan button foreground contrast (`#061326` on `#38BDF8`) for extra visual crispness.
  - Align Home top-rank preview Pacer seed with League tab cohort list in offline demo mode.
  - Display a subtle active-choice checkmark when reopening `ConsentScreen` from Settings.
  - Highlight Day 1 active state more distinctly in the Daily Login streak modal.
  - Fine-tune vertical centering of FTUE Steps 1 & 3 hints on tall mobile viewports.
  - Add trailing bottom scroll padding in Shop list so scrollbar does not crowd trailing card edges.
  - Offset SnackBar margin above the bottom Web Preview demo banner to avoid brief overlap.
- *Design Confirmation (Not a Bug):* Placing a block without clearing a line awards `0` points until a row/column clears — this is intentional per authoritative [`docs/01-game-design-document.md`](01-game-design-document.md) §3.5.

---

## 5. Gate Status Summary

- **Gate A (Engineering, Superpowers QC, Chrome DevTools QC, Staging Deploy & Browser Human Playtesting):** **COMPLETE & PASSED** (`186/186` automated tests, `0` console errors, `100` Lighthouse A11y & SEO, `CLS 0.00`, `9/9` human UX flows passed).
- **Gate B (External Production Release Requirements):** Unchanged — live Firebase credentials, AdMob/UMP production IDs, Play Console signing/SKUs, hosted legal domain & trademark review, and physical Android device soak test remain tracked in [`12-build-report.md`](12-build-report.md), [`13-qa-report.md`](13-qa-report.md), and [`14-store-readiness.md`](14-store-readiness.md).
