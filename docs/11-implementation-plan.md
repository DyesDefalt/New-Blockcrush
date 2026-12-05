# KuboSnap (Working Title: Blockcrush) — Phase 1 Implementation Plan

**Engine Decision:** `D-013` — Flutter `3.50.0` (Dart `3.14.0`) + Flame `1.38.2`  
**Store Brand Decision:** `D-014` — **KuboSnap** (`com.kubosnap.app`); deterministic Daily Challenge seed keeps `"blockcrush-v1:" + YYYY-MM-DD` (UTC+7) per [`01-game-design-document.md`](01-game-design-document.md).

---

## 1.1 MVP Scope (`docs/07` §1)

- **Core Loop:** 8×8 grid, 3-block tray without rotation, drag & drop with 48dp lift offset, row/column line clears, combo, streak, game over, and instant restart.
- **Fair Deterministic Generator:** Weighted sampling across 21 shapes (`A`/`B`/`C` tiers with linear interpolation), anti-duplicate tray rule, zero impossible trays (max 20 draws + smallest-placeable fallback), soft pity (Classic only), and `xorshift64*` RNG.
- **Exact Scoring:** `base = 10 * cellsCleared` (intersection cells counted once), `comboMult = 1 + 0.5*(lines-1)`, `streakMult = min(1 + 0.1*(streak-1), 3.0)`, `perfectBonus = 300`, round half away from zero, 64-bit/53-bit safe.
- **Game Modes:** Classic Endless (MVP primary + 1× rescue if `score >= 500`) and Daily Challenge (`SHA256("blockcrush-v1:" + YYYY-MM-DD)` in UTC+7, 1 scored attempt/day + unlimited practice).
- **Onboarding (FTUE):** 3-step interactive onboarding under 30 seconds, zero ads, zero purchase popups, first 3 runs free of interstitials.
- **Meta & Economy:** Atomic JSON save with backup & version migration, XP & level progression, coins, 7-day daily login, Daily Challenge streak + 1 free monthly Grace Token, 3 daily missions, 10 achievements, 4 themes (Classic + Monochrome free; Sunset + Neon unlockable).
- **Ethical Monetization:** Interstitial strictly at Classic run end matching all 11 policy conditions, opt-in Rewarded (Rescue w/ 250-coin alternative, Double Coins, Daily Gift 3/day), Banner only on menu screens, Remove Ads IAP + Coin Packs + Themes via Google Play Billing, honest disclosure (no "no ads" claim while rewarded ads remain optional).
- **Privacy & Consent:** UMP consent gate before AdMob initialization, non-personalized fallback, consent re-entry & data deletion options, zero PII in analytics.
- **Competitive Weekly League & Daily Rank:** Cohort-50 Bronze–Diamond league (best single Classic run), server-validated scores via Firebase Auth (anonymous) + Firestore + Cloud Functions + App Check, top-10 async replay validation, and hard-coded `"Pacer"` labeled bots (`cold_start` → `hybrid` → `organic` → `off`).
- **Accessibility & Localization:** Colorblind palette + geometric shape glyphs, first-class reduced motion (reachable in ≤2 taps), separate music/SFX/haptic toggles, ≥48dp touch targets, ≥4.5:1 contrast, ≤3Hz visual flash, screen-reader board summary, full `id` & `en` ARB localization.
- **Store & Compliance Assets:** Store metadata (`id`/`en`), content rating, Data Safety, Privacy Policy, Terms of Service, original procedural audio & geometric iconography, and GitHub Actions CI.

---

## 1.2 Pure-Dart Core Module Plan (`app/lib/core/`, zero Flutter imports)

| Module | File(s) | Responsibilities |
|---|---|---|
| **Tuning** | `app/lib/core/tuning.dart` | Single source of truth mirroring `docs/01`, `docs/02`, `docs/06`, `docs/10` constants (grid size, weights, scoring, caps, league tiers, pacer thresholds). |
| **BitMask64** | `app/lib/core/bitmask64.dart` | Dual-32-bit `(lo, hi)` unsigned 64-bit bitmask guaranteeing bit-exact parity across Dart VM (Android), `dart2js` (Web), and TypeScript. |
| **Board** | `app/lib/core/board.dart` | 8×8 occupancy mask + `Uint8List(64)` color IDs; `canPlace`, `place`, `clearFullLines` (returns cellCount, lineCount, clearMask), `findTwoMostFilledRows`, `clearRows`, `anyPlacementFor`. |
| **Piece Catalog** | `app/lib/core/piece_catalog.dart` | All 21 shapes as declarative cell offsets, A/B/C weights, automatic 4-rotation generation + deduplication matching exact `Rotasi` counts. |
| **Deterministic RNG** | `app/lib/core/rng.dart` | `xorshift64*` using exact 64-bit unsigned limb arithmetic (`seed == 0` fallback `0x9E3779B97F4A7C15`), cross-platform parity with TypeScript backend. |
| **Daily Seed** | `app/lib/core/daily_seed.dart` | Computes UTC+7 date (`YYYY-MM-DD`) and `SHA256("blockcrush-v1:" + date)` first 8 bytes big-endian `BitMask64`/u64 seed. |
| **Generator** | `app/lib/core/piece_generator.dart` | Linear weight interpolation (`A→B→C`), weighted draw with replacement, anti-3-identical check, placeable check, max 20 attempts, deterministic smallest-placeable fallback, soft pity (`×1.2` on `I2/I3/L3/O2`, 4 clearless placements trigger, max 3 consecutive triggers, disabled in Daily). |
| **Scoring** | `app/lib/core/scoring.dart` | Pure integer tenths implementation of `roundHalfAwayFromZero(10 * cells * comboMult * streakMult) + perfectBonus`, streak updates, theoretical max helper, overflow cap. |
| **Run State & Rescue** | `app/lib/core/run_state.dart` | Sealed/enum `RunPhase`, `GameMode`, `RunEngine`, `Rescue` (`score >= 500`, max 1/run, clears 2 most-filled rows, refills guaranteed-placeable tray), `PlacementRecord`, `ReplayLog`. |
| **Replay Validator** | `app/lib/core/replay_validator.dart` | Replays `seed + mode + placements + rescueAtPlacements` and verifies exact board legality, final score, lines, and SHA-256 `replayHash`. |
| **Save & Migration** | `app/lib/core/save_data.dart` | Immutable/copyWith `SaveData` schema matching `docs/06` §8 (`version: 1`, `player`, `settings`, `entitlements`, `daily`, `stats`, `leaderboard`, `flags`, `economy`) + `SaveMigrator`. |
| **Economy** | `app/lib/core/economy.dart` | `RewardService` handling coin/XP grants, level ups, 7-day daily login, Daily Challenge streak + monthly Grace Token, 3 daily missions, 10 achievements, shop unlocks, idempotency keys, and daily caps. |
| **Interstitial Policy** | `app/lib/core/interstitial_policy.dart` | Exact 11-gate `canShowInterstitial(...)` pure decision function matching `docs/02` §2.2. |
| **Leaderboard & Pacer** | `app/lib/core/leaderboard_models.dart`, `app/lib/core/pacer.dart` | 5-step comparator, promotion/demotion & season rewards, display name filter (`max 14`, profanity/URL/phone/impersonation block), Pacer engine (`cold_start`/`hybrid`/`organic`/`off`, max 1 top-3, max 3 top-10, hard-coded `"Pacer"` label). |
| **Service Ports** | `app/lib/core/service_ports.dart` | Pure-Dart abstract interfaces for Save, Analytics, Ads, IAP, RemoteConfig, Consent, Audio, Haptics, Clock, and Leaderboard. |

---

## 1.3 External Packages (Verified via Context7 & `pub.dev` / `npm`)

### Flutter / Dart (`app/pubspec.yaml`)
| Package | Version | License | Tier | Purpose |
|---|---|---|---|---|
| `flame` | `^1.38.2` | MIT | Required | Game canvas, drag callbacks, particles, effects |
| `crypto` | `^3.0.8` | BSD-3-Clause | Required | SHA-256 daily seed & replay hash |
| `path_provider` | `^2.1.6` | BSD-3-Clause | Required | Local atomic JSON save file path |
| `intl` | `^0.20.3` (`0.20.3` in `pubspec.lock`) | BSD-3-Clause | Required | Number/date formatting & ARB l10n |
| `flutter_localizations` | SDK | BSD-3-Clause | Required | ID/EN localization delegates |
| `audioplayers` | `^6.8.1` | MIT | Required | Original SFX & dual-layer music playback |
| `google_mobile_ads` | `^9.2.0` | Apache-2.0 | Optional (`!kIsWeb`) | AdMob + UMP consent SDK |
| `in_app_purchase` | `^3.3.1` | BSD-3-Clause | Optional (`!kIsWeb`) | Google Play Billing IAP |
| `firebase_core` | `^5.2.0` | BSD-3-Clause | Optional | Firebase initialization |
| `firebase_auth` | `^7.1.0` | BSD-3-Clause | Optional | Anonymous player auth |
| `cloud_firestore` | `^7.2.0` | BSD-3-Clause | Optional | Leaderboard read queries & cache |
| `cloud_functions` | `^7.1.0` | BSD-3-Clause | Optional | Callable run submission & moderation |
| `firebase_analytics` | `^13.1.0` | BSD-3-Clause | Optional | PII-free event telemetry |
| `firebase_remote_config` | `^7.1.0` | BSD-3-Clause | Optional | Caps & kill-switch configuration |
| `firebase_app_check` | `^0.5.2` | BSD-3-Clause | Optional | Play Integrity attestation |
| `flutter_lints` | `^6.0.0` | BSD-3-Clause | Required (dev) | Lint enforcement |

### Backend (`backend/functions/package.json`)
| Package | Version | License | Purpose |
|---|---|---|---|
| `firebase-functions` | `^7.4.0` | MIT | Cloud Functions v2 (`onCall`, `onSchedule`, App Check) |
| `firebase-admin` | `^14.5.1` | Apache-2.0 | Firestore Admin writes, transactions, Auth |
| `typescript` | `^5.8.3` / `^7.0.2` (dev) | Apache-2.0 | TypeScript compiler |
| `vitest` | `^5.1.2` (dev) | MIT | Unit & parity test runner |
| `@firebase/rules-unit-testing` | `^6.0.0` (dev) | Apache-2.0 | Firestore rules verification |

---

## 1.4 Risk Mitigation Mapping (`docs/07` §7)

| ID | Risk (`docs/07` §7) | Concrete Mitigation in This Build |
|---|---|---|
| **R1** | Brand name collision | Rename store brand/package to **`KuboSnap`** (`com.kubosnap.app`); 0 Play Store collisions verified; automated grep confirms no `"Block Blast"` / `"Block Crush"`. |
| **R2** | Clone accusation | Original geometric faceted icon, custom procedural audio (`tools/generate_audio.py`), distinct UI palette, and documented provenance in `docs/09`. |
| **R3** | Ads policy strike | 11-condition `InterstitialPolicy` unit-tested, UMP consent before AdMob init, `MaxAdContentRating.g`, `nonPersonalizedAds` fallback, zero gameplay ads. |
| **R4** | Low retention | Smooth difficulty tiers A/B/C, satisfying juice effects (`docs/01` §6), Daily Challenge + Grace Token + 3 daily missions + 10 achievements. |
| **R5** | Core not fun | Tactile 48dp drag lift, ghost preview, snap bounce, progressive combo chimes, and Flame 60fps loop validated via simulation & Chrome preview. |
| **R6** | Low-end frame drop | Fixed 120-slot `ParticlePool`, pooled floating texts, precomputed bitmasks (`BitMask64`), 0B hot-loop allocation, `reducedMotion` option. |
| **R7** | IAP validation complexity | `PlayBillingIapService` acknowledges consumables, restores non-consumables, marks unverified receipts `pending` + logs (never fakes success). |
| **R8** | Save corruption | Atomic temp-write → flush → `.bak` backup → rename, schema versioning (`SaveMigrator`), backup auto-recovery tested. |
| **R9** | Daily timezone bug | Explicit `UTC+7` (`Asia/Jakarta`) calculation in `DailySeed`, persisted challenge date, and server-side UTC+7 season boundary checks. |
| **R10** | Scope creep | Strictly limited to `docs/07` §1 MVP (Classic + Daily + Weekly League + Shop + Settings); Journey/Season Pass deferred. |
| **R11** | AI code hallucination | Context7/pub.dev verified package APIs, strict `flutter analyze`, automated tests, and cross-language golden replay vectors. |
| **R12** | Unlicensed assets | 100% self-authored Python-generated WAV/PNG assets + MIT/BSD/Apache dependencies audited in `docs/09`. |
| **R13** | Pacers perceived as fake humans | Hard-coded `PacerBadge` widget (`Icons.smart_toy_outlined` + `"Pacer"`) + runtime fail-closed guard + widget test assertion. |
| **R14** | League score cheating | Client writes denied in `firestore.rules`, `submitRun` checks App Check + rate limits + theoretical score + async top-10 `ReplayValidator`. |
| **R15** | Empty cold-start cohorts | `seedPacers` (`cold_start` → `hybrid` → `organic` → `off`) enforces max 1 top-3 and max 3 top-10 static pacers. |
| **R16** | Toxic display names | Regex + profanity/URL/phone/impersonation filter in core & backend, max 14 chars, anonymous `Player-XXXX` default, `reportPlayer` & `optOutLeaderboard`. |
| **R17** | Firestore read costs | Cohort limit 50, separate `me` query, 30s client cache, composite indexes (`firestore.indexes.json`). |
| **R18** | Season rollover race | `finalizeSeason` uses transactional `season_locks/{seasonId}` document so double runs cannot double-pay rewards. |

---

## 1.5 Test Plan

| Layer | Scope & Key Assertions | Command |
|---|---|---|
| **Core Unit & Property (`app/test/core/`)** | 1,000-run determinism, 10,000-tray 0% dead trays, all 21 piece rotations/weights, GDD §3.5 scoring & intersection single-count, rescue `>=500` gate, UTC+7 daily seed, save migration, economy invariants (no double claim, caps, non-negative), 11-gate interstitial matrix, league tie-breakers, pacer caps, golden replay vectors. | `flutter test test/core/` |
| **Services Integration (`app/test/services/`)** | Atomic save + backup recovery, FakeAdService cap matrix, FakeConsentService before init + NPA fallback, FakeIapService purchase/pending/restore, PII-free analytics & 50-event buffer, FakeLeaderboard offline queue & cache. | `flutter test test/services/` |
| **Flame Game (`app/test/game/`)** | Particle pool hard cap 120, reduced motion disables shake/particles/slow-mo, 48dp drag lift offset, release-outside cancel, colorblind glyph toggle. | `flutter test test/game/` |
| **UI, L10n & A11y (`app/test/ui/`)** | Mandatory `PacerBadge` & fail-closed guard test, 3-step FTUE <30s & 0 ads, 48dp touch targets, `TextScaler(1.5)` zero overflow at `360×800`, `Semantics` board summary, Shop confirmation & honest copy, `id`/`en` toggle. | `flutter test test/ui/` |
| **Backend & Rules (`backend/functions/test/`)** | `submitRun` auth/rate-limit/max-score/idempotency, `getLeaderboard` pagination, `finalizeSeason` idempotency & no-pacer-reward, `seedPacers` lifecycle & caps, Dart↔TS `shared/golden_replays.json` parity, `firestore.rules` client-write deny checks. | `npm test` (Vitest + Emulator if available) |
| **Web Layout & Chrome DevTools** | Release web build at `390×844` mobile viewport, 0 console errors, visual screenshot verification across Consent/FTUE, Home, Game, League, Shop, Settings. | `flutter build web --release` + Chrome DevTools MCP |
| **Android Packaging** | Debug APK and Release AAB builds configured for `minSdk 26`, `targetSdk 35`, portrait lock. | `flutter build apk --debug` & `flutter build appbundle --release` |
