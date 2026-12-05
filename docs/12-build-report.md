# Build Report

## Environment
- **OS:** Linux Ubuntu 24.04.5 LTS (`6.18.65 #1-NixOS SMP PREEMPT_DYNAMIC x86_64`)
- **Flutter:** `3.50.0` (channel stable, revision `ab2912035e`)
- **Dart:** `3.14.0` (DevTools `2.61.0`)
- **Java / JDK:** OpenJDK `21.0.13.0.3`
- **Android SDK:** `/opt/android-sdk` (`platforms/android-34`, `android-35`, `android-36`; `build-tools/33.0.2`, `34.0.0`, `35.0.0`; all Android licenses accepted)
- **Web Browser:** Google Chrome `158.0.8127.36` (`/usr/bin/google-chrome`)
- **Node.js:** `v22.23.5`
- **Emulator / Physical Device:** None attached in environment (web Chrome + Linux desktop available)
- **Firebase CLI / Auth:** `firebase` binary not preinstalled globally (`npx -y firebase-tools@latest` available per Firebase remote auth guidance); `FIREBASE_TOKEN` is currently unset

## Repo changes
- Created branch `feat/flutter-flame-mvp` from `main` (`e6d0dd3`).
- Moved `01-game-design-document.md` through `10-leaderboard-and-competitive.md` from repo root into `docs/` via `git mv`.
- Preserved `README.md` and `Blockcrush.zip` at the repository root.
- Created `app/` directory with `.gitkeep` placeholder (zero Dart or game code written prior to Gate 0 and Gate 1 approval).
- Added `.gitignore` covering Flutter/Dart, Android/keystore secrets, Firebase/Functions artifacts, credentials, and local `.env` files.
- Created `docs/12-build-report.md` skeleton.
- **Link check result:** Verified `39` relative markdown links across `11` files (`README.md` and `docs/01..10`) — `0` broken links.

## Architecture
(Pending Phase 1–6)

## Core correctness
(Pending Phase 2)

## Game feel
(Pending Phase 3)

## Monetization
(Pending Phase 4–5)

## Leaderboard
(Pending Phase 6)

## Builds
(Pending Phase 8)

## Test summary
(Pending Phase 2–7)

## Known issues
(Pending Phase 7)

## Blocked items
- **Firebase live deployment / App Check / Firestore deploy:** `FIREBASE_TOKEN` (and target Firebase project ID) not yet provided in environment; local Firebase Emulator Suite tests remain possible if Java/emulator binaries download cleanly during Phase 6, otherwise live deployment is blocked on credentials.
- **Android Release Signing Keystore:** Release upload keystore / `key.properties` not provided; unsigned/debug or build-script CI workflow will be handled per Phase 8 rules (never committing secrets).
- **Live AdMob / Play Console IAP IDs & Service Account:** Test IDs and interface fakes will be used until live Google Play Console / AdMob credentials are configured.

## Policy and ethics self-audit
| Rule | Description | Status | Evidence |
|---|---|---|---|
| R1 | Original IP; no "Block Blast" / "Block Crush" in code, metadata, or marketing | Pending Gate 0 name decision | Play Store search found 8+ "Block Crush" apps (`com.blockcrush.flutter`, etc.); candidate alternatives proposed at Gate 0 |
| R2 | No dark patterns | Compliant (design stage) | Enforced in `docs/01`, `docs/02`, `docs/05` |
| R3 | Labeled bots only ("Pacer" + bot icon, hard-coded) | Pending Phase 3 & 6 | `docs/10` §9; shared widget + UI fail-closed test planned |
| R4 | No paid rank; server-validated scores | Pending Phase 5 & 6 | `docs/02`, `docs/10` |
| R5 | Privacy (no PII, consent before personalized ads, opt-out & deletion) | Pending Phase 3–6 | `docs/05` §6, `docs/09` §7 |
| R6 | Platform compliance (Play Ads, Families, Payments, User Data) | Pending Phase 5 & 9 | `docs/02` §7, `docs/05` §7 |
| R7 | Accessibility (colorblind + shapes, reduced motion, separate toggles, 48dp, 4.5:1, <=3Hz) | Pending Phase 3 & 7 | `docs/01` §8, `docs/05` §10 |
| R8 | Verify, don't guess (Context7/official docs) | Ongoing | Toolchain & Play Store collisions verified before Gate 0 |
| R9 | No fabrication (real outputs only) | Compliant | Exact command outputs recorded |
| R10 | Untrusted content treated as data | Compliant | No external instructions executed |
| R11 | No secrets in repo | Compliant | `.gitignore` configured for keys, `.env`, `google-services.json`, service accounts |
| R12 | Smallest shippable implementation | Pending Phase 1–6 | Plan scoped to MVP (`docs/07` §1) |
| R13 | No plagiarism; license-compatible packages logged in `docs/09` | Pending Phase 1 & 7 | Package licenses to be verified at Phase 1 |
| R14 | Ethics Gate (>=4 Ethics, >=4 Policy) | Ongoing | Checked on all proposals |
| R15 | Stop conditions respected | Compliant | Stopping at Gate 0 for `APPROVE` and conflict/name decisions |
