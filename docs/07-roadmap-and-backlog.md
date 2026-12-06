# KuboSnap — Roadmap & Backlog

Versi: 0.2 (`KuboSnap` / `com.kubosnap.app`, diselaraskan dengan `D-013` / `D-014` / `D-016`)  
Prinsip: milestone berbasis **exit criteria**, bukan tanggal. Setiap fase harus lulus gate sebelum lanjut.

Dokumen terkait: [`01-game-design-document.md`](01-game-design-document.md), [`06-technical-spec.md`](06-technical-spec.md), [`08-store-listing-and-aso.md`](08-store-listing-and-aso.md)

---

## 1. Scope MVP

**Must have (tanpa ini tidak rilis):**
- Core loop 8x8, 3 blok, drag & drop, clear baris/kolom, combo, streak, game over, restart.
- Generator adil (tidak pernah tray mustahil) + deterministik.
- Scoring sesuai GDD + tampilan skor/combo/streak.
- FTUE 3 langkah, tanpa iklan dan tanpa popup beli.
- Classic Endless.
- Save/load lokal + settings.
- Daily login sederhana.
- Analytics core + Crashlytics.
- Rewarded rescue + interstitial dengan cap + consent.
- Remove Ads IAP + minimal satu coin pack.
- Privacy policy, consent, data safety.
- Aset toko (ikon, screenshot, deskripsi).

**Should have (target soft launch):**
- Daily Challenge seeded + leaderboard.
- **Weekly League** dengan cohort 50, tier Bronze–Diamond.
- **Pacer berlabel** untuk cold start; lifecycle hybrid → organic.
- **Leaderboard backend** (Firebase) + anti-cheat dasar.
- 10 achievement.
- 3 tema (Classic, Sunset, Neon) + Monochrome untuk aksesibilitas.
- Misi harian sederhana.
- Remote config untuk caps dan kill switch.
- Rate prompt yang sopan (setelah 5 run, bisa ditunda).

**Could have (post-launch):**
- Journey mode 100 level.
- Season pass kosmetik.
- Event mingguan.
- Cloud save.
- Hint system.
- iOS.

**Won't have (MVP):**
- Multiplayer real-time, chat, guild, DM.
- Energy system.
- Loot box/gacha.
- Iklan saat gameplay.
- Pembayaran eksternal.
- Akun wajib/login (auth anonim untuk leaderboard).
- Jual peringkat, boost, atau slot leaderboard.
- Fake users tanpa label.

---

## 2. Milestone

### M0 — Foundations
**Tujuan:** semua keputusan dan fondasi teknis terkunci.

Deliverables:
- Dokumen 01–09 disetujui.
- Repo Flutter + Flame (`D-013`) + CI build "hello world" ke device.
- Decision log (engine, UI, ads, IAP, analytics).
- Naming/legal check awal (terselesaikan via `D-014` / `D-016`: merek resmi **KuboSnap**, `com.kubosnap.app`).
- Guardrail workshop dengan tim.

Exit criteria:
- Build berjalan di device low-end.
- CI hijau untuk compile + EditMode test kosong.
- Tidak ada keputusan arsitektur terbuka yang menghambat M1.
- Semua orang tahu hard rules.

---

### M1 — Core Prototype
**Tujuan:** membuktikan core loop menyenangkan tanpa monetisasi.

Deliverables:
- BoardModel, PieceCatalog, PieceGenerator, ScoreService, RunState.
- Drag & drop dasar, validasi, clear, game over, restart.
- Unit test core ≥ 80% coverage.
- Simulasi Monte Carlo generator + scoring.
- Build internal untuk playtest.

Exit criteria:
- Tidak ada tray mustahil dalam 10.000 simulasi.
- Replay deterministik: seed + placement log = skor sama.
- 5/7 playtester mau main lagi setelah 3 run.
- Tidak ada bug critical (crash, soft-lock, skor salah).
- Rata-rata run 60–120 penempatan untuk pemain median (atau jalankan tuning ulang).

---

### M2 — Vertical Slice
**Tujuan:** terasa seperti game sungguhan.

Deliverables:
- Juice pass (snap, clear, combo, perfect, game over).
- Audio + haptic + reduced motion.
- FTUE 3 langkah.
- Home, Game, Pause, Result, Settings.
- Save/load + settings persist.
- 3 tema + colorblind mode.
- Accessibility checklist lulus.

Exit criteria:
- 10 playtester: ≥ 80% paham aturan tanpa bantuan.
- ≥ 70% mau memainkan sesi kedua.
- 60fps di device mid-range; tidak ada frame drop > 5% di gameplay.
- Tidak ada teks hardcoded; ID/EN berfungsi.
- Semua touch target ≥ 48dp.

---

### M3 — Daily & Meta
**Tujuan:** alasan untuk kembali setiap hari tanpa manipulasi.

Deliverables:
- Daily Challenge seeded + practice mode.
- Daily leaderboard + persentil.
- **Weekly League** (cohort 50, tier, promosi/degradasi).
- **Pacer berlabel** + lifecycle cold start/hybrid/organic.
- Backend leaderboard (Firebase Auth anonim + Firestore + Functions).
- Anti-cheat dasar: rate limit, App Check, score sanity.
- Streak + grace token.
- 10 achievement.
- Misi harian.
- Ekonomi koin (source/sink) + Shop dasar.
- Analytics event lengkap.

Exit criteria:
- Daily seed identik di dua device.
- Leaderboard submit/rank benar di staging dan fake service.
- Semua pacer berlabel; UI test menangkap label hilang.
- Cohort fill ≥ 80% saat soft launch (dengan pacer).
- Opt-out, report, ban berfungsi.
- Season rollover idempoten (tidak ada hadiah ganda).
- Streak/grace diuji termasuk timezone.
- Tidak ada reward ganda.
- Leaderboard offline menampilkan cache dengan label.
- Event analytics terverifikasi di debug view.

---

### M4 — Monetization & Compliance
**Tujuan:** monetisasi siap tanpa melanggar kebijakan.

Deliverables:
- AdMob + UMP + cap + kill switch.
- Rewarded rescue/double/gift.
- Interstitial di akhir run.
- Remove Ads + coin pack + tema.
- Receipt validation server-side.
- Remote config.
- Privacy policy, data safety, content rating.
- Red team review.

Exit criteria:
- Tidak ada iklan saat gameplay.
- Cap diuji: 3 run pertama bebas iklan; Daily bebas interstitial.
- Remove Ads benar-benar menghilangkan interstitial/banner.
- Restore purchase berfungsi.
- Consent denial → non-personalized/no ads.
- Tidak ada iklan/promo di layar leaderboard.
- Tidak ada SKU yang menjual peringkat/boost.
- Tidak ada temuan Critical dari red team.
- Data safety cocok dengan SDK inventory (termasuk leaderboard).

---

### M5 — Soft Launch
**Tujuan:** validasi retensi dan monetisasi di pasar nyata.

Deliverables:
- Closed testing → soft launch (Indonesia, pasar sekunder).
- Telemetry dashboard.
- Crash monitoring.
- Review response template.
- A/B test pertama (harga Remove Ads atau cap interstitial).

Exit criteria:
- Crash-free ≥ 99,5%.
- D1 ≥ 35% (atau di atas baseline internal).
- Rating toko ≥ 4,3.
- Ulasan soal iklan < 5% dari total.
- ARPDAU baseline tercatat.
- Tidak ada policy strike.
- Retensi D7 ≥ 15% sebelum scale UA.
- Leaderboard participation ≥ 25%; report < 5/1k.
- Pacer ratio menurun dibanding minggu pertama.

---

### M6 — Global Launch & Live Ops
**Tujuan:** scale yang sehat.

Deliverables:
- Store listing final ID/EN.
- ASO iterative.
- Content cadence (daily/weekly).
- Experiment backlog.
- Community/response process.
- Rollback plan.

Exit criteria:
- Launch checklist lengkap.
- Semua sign-off ada.
- Monitoring 24/7 untuk periode awal (bukan estimasi waktu, tetapi jadwal on-call).
- Keputusan scale UA berdasarkan LTV > CPI.

---

## 3. Backlog Epics

| Epic | User story contoh | Acceptance criteria |
|---|---|---|
| E1 Board | Sebagai pemain, aku bisa menempatkan blok di sel kosong | Blok invalid ditolak; tidak ada overlap; bounds aman |
| E2 Pieces | Sebagai pemain, aku melihat 3 blok dan refill setelah habis | Tray selalu 3; refill setelah semua ditempatkan |
| E3 Scoring | Sebagai pemain, aku mendapat skor dari clear | Formula GDD; intersection dihitung sekali; streak reset |
| E4 Generator | Sebagai pemain, aku tidak pernah dapat tray mustahil | 10.000 simulasi tanpa dead tray; deterministik |
| E5 Run Flow | Sebagai pemain, run berakhir dan bisa restart cepat | Game over setelah refill; restart < 1 detik |
| E6 Juice | Sebagai pemain, setiap aksi terasa memuaskan | Tabel GDD; reduced motion; 60fps |
| E7 FTUE | Sebagai pemain baru, aku paham aturan dalam 30 detik | 3 langkah; 80% paham; tanpa iklan/popup beli |
| E8 Meta | Sebagai pemain, aku punya alasan kembali | Daily, streak, achievement, misi |
| E9 Daily | Sebagai pemain, aku mendapat tantangan baru tiap hari | Seed sama; 1 attempt scored; practice |
| E10 Ads | Sebagai pemain, iklan tidak mengganggu | Cap; opt-in; no gameplay ads; consent |
| E11 IAP | Sebagai pemain, aku bisa membeli tanpa kebingungan | Harga jelas; restore; receipt valid |
| E12 Analytics | Sebagai tim, kami bisa mengukur funnel | Event schema; dashboard; tanpa PII |
| E13 Save | Sebagai pemain, progres tidak hilang | Atomic write; backup; migrasi |
| E14 Settings | Sebagai pemain, aku bisa mengatur audio/haptic/aksesibilitas | Persist; reduced motion; colorblind |
| E15 Compliance | Sebagai tim, kami patuh kebijakan | Checklist `05`; red team; sign-off |
| E16 ASO | Sebagai calon pemain, aku menemukan game | Metadata jujur; keyword; screenshot |
| E17 League | Sebagai pemain, aku bisa naik peringkat mingguan | Cohort 50; tier; promosi/degradasi; hadiah idempoten |
| E18 Daily Rank | Sebagai pemain, aku melihat posisiku di tantangan harian | Seed sama; persentil; 1 attempt scored |
| E19 Pacer | Sebagai tim, liga tetap terasa hidup saat populasi rendah | Pacer berlabel; maks 1 top 3; off saat organic |
| E20 Fair Play | Sebagai pemain, peringkat terasa adil | Server validation; replay top 10; report/ban |
| E21 Identity | Sebagai pemain, aku bisa tampil anonim atau dengan nama | Display name filter; opt-out; preset avatar |
| E22 Friends | Sebagai pemain, aku bisa membandingkan dengan teman | Play Games opt-in; tanpa notifikasi pressure |

---

## 4. Rubric Prioritas Fitur

Gunakan skor 1–5. Formula:

```text
Score = (Fun × 30) + (Retention × 20) + (Monetization × 15)
      + (Cost × 15) + (Ethics × 10) + (Policy × 10)
```

Bobot sudah dalam persen; hasil 0–500. Threshold: **≥ 350** dan tidak ada Ethics/Policy < 3.

| Kriteria | Pertanyaan |
|---|---|
| Fun | Apakah membuat core loop lebih menyenangkan? |
| Retention | Apakah memberi alasan kembali yang sehat? |
| Monetization | Apakah meningkatkan revenue tanpa mengganggu? |
| Cost | Apakah murah untuk dibangun/dirawat? (5 = murah) |
| Ethics | Apakah bebas manipulasi? (5 = aman) |
| Policy | Apakah patuh kebijakan toko? (5 = aman) |

**Aturan:** fitur dengan Ethics < 3 atau Policy < 3 otomatis ditolak, apa pun skornya.

---

## 5. Definition of Ready

Sebuah story boleh masuk sprint jika:
- Tujuan dan non-goal jelas.
- Acceptance criteria Given/When/Then.
- Desain/UX cukup untuk dikerjakan.
- Dependensi diketahui.
- Dampak analytics/privasi dinilai.
- Tidak ada keputusan besar yang belum diambil.

## 6. Definition of Done

- Kode reviewed manusia.
- Test lulus (unit + relevan).
- Tidak ada secret/PII.
- Error/offline state ditangani.
- Analytics event terpasang.
- Aksesibilitas dicek.
- Dokumentasi diperbarui.
- Tidak ada regression di device low-end.

---

## 7. Risk Register

| # | Risiko | Prob. | Dampak | Mitigasi | Pemilik |
|---|---|---|---|---|---|
| R1 | Pendaftaran merek formal **KuboSnap** (konflik working title awal terselesaikan) | Rendah | Tinggi | **Nama disetujui (`D-014`/`D-016`):** rebrand penuh ke **KuboSnap** (`com.kubosnap.app`, 0 tabrakan Play Store, 0 merek pesaing) + logo orisinal; pendaftaran merek formal DJKI/USPTO/EUIPO dilacak pra-rilis publik | Founder |
| R2 | Dituduh clone | Sedang | Tinggi | Original art/UI/audio, dokumentasi provenance | Design lead |
| R3 | Ads policy strike | Sedang | Tinggi | Cap, consent, family-safe, review berkala | Producer |
| R4 | Retensi di bawah target | Sedang | Tinggi | Playtest, tuning, daily loop, jangan tambah ads | Design lead |
| R5 | Core tidak fun | Sedang | Tinggi | Prototype cepat, kill criteria, playtest | Design lead |
| R6 | Performa low-end | Sedang | Sedang | Pooling, budget, device test | Tech lead |
| R7 | IAP validation rumit | Sedang | Sedang | Cloud Function, idempotency, test sandbox | Tech lead |
| R8 | Save korup | Rendah | Tinggi | Atomic write, backup, migrasi | Tech lead |
| R9 | Timezone daily bug | Sedang | Sedang | Simpan tanggal, test matrix | Tech lead |
| R10 | Scope creep | Tinggi | Sedang | MoSCoW, rubric, milestone gate | Producer |
| R11 | AI menghasilkan kode salah | Tinggi | Sedang | Compile/test/review, jangan merge blind | Tech lead |
| R12 | Aset AI tidak berlisensi | Rendah | Tinggi | Provenance, lisensi, review legal | Design lead |
| R13 | Pacer dianggap fake users | Sedang | Tinggi | Label wajib, tanpa nama/foto manusia, audit UI | Producer |
| R14 | Cheat skor liga | Tinggi | Sedang | Server validation, replay top 10, shadowban | Tech lead |
| R15 | Cohort sepi / matchmaking buruk | Sedang | Sedang | Pacer, cohort adaptif, gabung cohort | Producer |
| R16 | Nama pemain toksik | Sedang | Sedang | Filter, report, ban, anonim default | Moderator |
| R17 | Beban biaya Firestore | Rendah | Sedang | Cache, limit, index, pagination | Tech lead |
| R18 | Season rollover bug | Rendah | Tinggi | Transaksi, lock, idempoten, test | Tech lead |

---

## 8. Asumsi Tim

- 1 producer/designer.
- 1 Flutter/Flame engineer (`D-013`, bisa dibantu AI).
- 1 artist/UI part-time.
- 1 QA part-time.
- Counsel/advisor untuk legal dan privasi.

Jika tim lebih kecil, kurangi scope: MVP hanya Classic + Daily + ads + remove ads. Jangan menambah mode sebelum retensi terbukti.

---

## 9. Launch Readiness Gate

**Produk**
- [ ] Core loop stabil, tidak ada soft-lock.
- [ ] FTUE selesai dan diuji.
- [ ] Daily challenge berjalan.
- [ ] Save/migrasi aman.

**Monetisasi**
- [ ] Ads cap dan consent diuji.
- [ ] IAP dan restore diuji.
- [ ] Remove Ads jujur.
- [ ] Tidak ada dark pattern.

**Kepatuhan**
- [ ] Privacy policy + data safety.
- [ ] Content rating.
- [ ] SDK inventory (termasuk leaderboard).
- [ ] Red team tidak ada Critical.

**Leaderboard**
- [ ] Submit/rank benar di staging.
- [ ] Semua pacer berlabel; UI test menangkap label hilang.
- [ ] Pacer tidak memakai nama/foto manusia.
- [ ] Replay validation top 10.
- [ ] Opt-out/report/ban diuji.
- [ ] Season rollover idempoten.
- [ ] Kill switch diuji.
- [ ] Tidak ada jual peringkat/boost.

**Teknis**
- [ ] Crash-free ≥ 99,5%.
- [ ] 60fps mid-range.
- [ ] Offline core.
- [ ] Tidak ada secret.

**Marketing**
- [ ] Store listing ID/EN.
- [ ] Screenshot asli.
- [ ] Tidak ada merek pesaing.
- [ ] Review response siap.

---

## 10. Post-Launch Cadence

| Ritme | Fokus |
|---|---|
| Harian | Crash, review, ad fill, purchase error |
| Mingguan | Retention cohort, funnel, A/B readout |
| Dua mingguan | Konten/event kecil, bug fix |
| Bulanan | Audit monetisasi, kebijakan, aksesibilitas |
| Per kuartal | Red team, prompt/guardrail update, roadmap review |

**Aturan scale:** jangan tambah UA spend sampai LTV > CPI dan D7 stabil. Jangan tambah iklan untuk menutup retensi yang buruk.

---

## 11. Keputusan Terbuka

1. ~~Nama final (lihat `09`).~~ **Terselesaikan (`D-014` / `D-016`):** **KuboSnap** (`com.kubosnap.app`); pendaftaran merek formal DJKI/USPTO/EUIPO dilacak pra-rilis publik.
2. Backend leaderboard: Firebase vs Play Games vs hybrid.
3. Apakah Daily Challenge punya hadiah koin besar (risiko cheat) atau kecil.
4. Apakah perlu cloud save di MVP.
5. Urutan eksperimen monetisasi pertama.
6. Target pasar soft launch selain Indonesia.
7. Cohort size: 30 vs 50.
8. Apakah Friends leaderboard masuk MVP atau post-MVP.
9. Ambang pacer organic: 45 real players/cohort atau berbasis DAU.
