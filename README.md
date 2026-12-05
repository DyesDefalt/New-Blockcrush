# Blockcrush — Dokumentasi Produk & AI Prompt Pack

Blockcrush adalah game puzzle blok original untuk Android/iOS: susun blok di grid 8x8, ledakkan baris/kolom, kejar combo dan streak, main offline kapan saja. Dokumen di repo ini adalah **sumber kebenaran tunggal** untuk desain, monetisasi, teknik, dan cara memakai frontier AI secara aman dan produktif.

> Status: pra-produksi. Belum ada kode game. Semua angka adalah hipotesis yang harus divalidasi lewat playtest dan soft launch.

---

## 1. Peta Dokumen

| Dokumen | Isi | Dipakai oleh |
|---|---|---|
| [`docs/01-game-design-document.md`](docs/01-game-design-document.md) | Visi, pillars, core loop, mekanik, scoring, difficulty, juice, retensi, aksesibilitas, KPI | Semua tim |
| [`docs/02-monetization-and-economy.md`](docs/02-monetization-and-economy.md) | Iklan, reward ad, IAP, remove ads, harga, ekonomi koin, proyeksi revenue, A/B test, aturan etis | Product, monetization |
| [`docs/03-ai-prompt-pack.md`](docs/03-ai-prompt-pack.md) | 17 prompt siap pakai + system prompt + output contract + tuning per model | Siapa pun yang memakai AI |
| [`docs/04-ai-workflow.md`](docs/04-ai-workflow.md) | Alur kerja bertahap, phase gate, manajemen konteks, review, definition of done | Producer, tech lead |
| [`docs/05-safety-guardrails.md`](docs/05-safety-guardrails.md) | Hard rules, daftar terlarang, prompt injection, privasi, perlindungan anak, checklist rilis | Semua tim |
| [`docs/06-technical-spec.md`](docs/06-technical-spec.md) | Stack, arsitektur, data model, algoritma, save, analytics, ads/IAP, performa, testing | Engineering |
| [`docs/07-roadmap-and-backlog.md`](docs/07-roadmap-and-backlog.md) | Milestone, exit criteria, backlog, rubric penilaian fitur, risk register | Producer |
| [`docs/08-store-listing-and-aso.md`](docs/08-store-listing-and-aso.md) | Nama, keyword, deskripsi ID/EN, screenshot, content rating, data safety | Marketing, launch |
| [`docs/09-brand-naming-and-legal.md`](docs/09-brand-naming-and-legal.md) | Risiko merek "Block Crush", IP clearance, lisensi aset AI, UU PDP/GDPR/COPPA | Founder, legal |
| [`docs/10-leaderboard-and-competitive.md`](docs/10-leaderboard-and-competitive.md) | Liga mingguan, daily rank, pacer berlabel, anti-cheat, backend, moderasi | Product, engineering |

Urutan baca yang saya sarankan: **01 → 05 → 02 → 03 → 04 → 06 → 10 → 07 → 08 → 09**.

---

## 2. Enam Prinsip yang Tidak Boleh Dilanggar

1. **Fun dulu, monetisasi belakangan.** Kalau core loop tidak menyenangkan tanpa iklan dan tanpa IAP, monetisasi tidak akan menyelamatkannya.
2. **Original, bukan clone.** Mekanik puzzle boleh dipelajari; aset, UI, suara, level, nama, dan metadata tidak boleh ditiru. Lihat `docs/09`.
3. **Engagement etis, bukan manipulasi.** Kita mengejar "layak dimainkan lagi", bukan "sulit berhenti". Tidak ada energy gate, loot box, fake urgency, atau iklan paksa di tengah permainan.
4. **Transparan.** Harga, isi reward, dan efek "remove ads" dijelaskan apa adanya. Tidak ada klaim "tanpa iklan" kalau rewarded ad masih opsional.
5. **Aman untuk semua umur.** Tanpa data pribadi yang tidak perlu, iklan family-safe, pembelian berbayar di balik konfirmasi, dan perlindungan untuk pemain di bawah umur.
6. **Kompetisi yang jujur.** Peringkat berasal dari skor yang divalidasi server. Bot pengisi liga selalu berlabel. Tidak ada peringkat yang bisa dibeli.

---

## 3. Cara Memakai Dokumen Ini dengan Frontier AI

Alurnya sengaja dibuat sederhana:

1. **Buka `docs/03-ai-prompt-pack.md`.** Copy `SYSTEM PROMPT` + `CONTEXT BLOCK` ke model apa pun.
2. **Pilih satu prompt sesuai fase.** Jangan menumpuk semua tugas dalam satu percakapan; satu prompt = satu artefak.
3. **Tempel hasilnya ke dokumen ini sebagai keputusan,** bukan ke chat. AI mengusulkan, manusia memutuskan.
4. **Jalankan Prompt 12 (Red Team)** sebelum fitur apa pun masuk backlog.
5. **Catat keputusan** di bagian Decision Log di bawah. Ini mencegah AI (dan manusia) mengulang diskusi yang sama.

Untuk model dengan guardrail tinggi, baca bagian **"Refusal Recovery"** di prompt pack. Kuncinya bukan mencari celah, tetapi merumuskan tujuan yang sah dengan bahasa yang tepat: *engagement dan retensi* — bukan *addiction* dan *manipulation*.

> Catatan jujur: nama model seperti "Fable 5.2", "Astra", "Neon", dan "Carbon" di brief awal saya perlakukan sebagai **profil kapabilitas**, bukan model yang bisa saya verifikasi. Prompt pack dibuat model-agnostic dan punya tabel tuning per profil. Selalu cek nama/versi model yang benar di provider masing-masing.

---

## 4. Decision Log

| # | Keputusan | Alasan | Status |
|---|---|---|---|
| D-001 | Grid 8x8, 3 blok per tray, tanpa rotasi | Standar genre, mudah dipahami, kedalaman dari penempatan | Accepted |
| D-002 | Mode MVP: Classic Endless + Daily Challenge | Cukup untuk retensi awal tanpa membengkakkan scope | Accepted |
| D-003 | Offline-first; online hanya untuk iklan, IAP, daily sync | Mayoritas sesi kasual terjadi tanpa koneksi stabil | Accepted |
| D-004 | Remove Ads sebagai non-consumable, rewarded ad tetap opsional | Etis dan sesuai ekspektasi pemain | Accepted |
| D-005 | Tanpa energy system dan tanpa loot box | Menghindari dark pattern dan risiko kebijakan toko | Accepted |
| D-006 | Nama "Blockcrush" berstatus working title | Ada game "Block Crush: Block Puzzle" di Play Store | Superseded by D-014 |
| D-007 | Engine utama Unity 6 LTS, alternatif Godot 4 | Ekosistem ads/IAP paling matang untuk Android | Superseded by D-013 |
| D-008 | Leaderboard: Weekly League cohort 50 + Daily + Friends | Kompetisi terasa personal, tidak menakutkan | Accepted |
| D-009 | Skor liga = skor terbaik satu run, bukan akumulasi | Mengurangi grind, kasual tetap kompetitif | Accepted |
| D-010 | Pacer untuk cold start, **wajib berlabel** | Menjaga liga terasa hidup tanpa fake social proof | Accepted |
| D-011 | Ranking divalidasi server, replay untuk top 10 | Mencegah cheat dan menjaga keadilan | Accepted |
| D-012 | Tanpa chat/DM; moderasi hanya display name | Menekan risiko moderasi dan keselamatan anak | Accepted |
| D-013 | Engine MVP: **Flutter 3.50 + Flame 1.38** dengan pure-Dart core di `app/lib/core/` | Android/Web toolchain tersedia & teruji; menghindari keterbatasan 32-bit WebGL lewat `BitMask64` | Accepted |
| D-014 | Brand Play Store: **KuboSnap** (`com.kubosnap.app`); salt Daily Challenge tetap `"blockcrush-v1:"` | Play Store search menemukan 8+ app "Block Crush" (termasuk `com.blockcrush.flutter`); "KuboSnap" 0 tabrakan & patuh R1 | Accepted |
| D-015 | Resolusi konflik spec C3–C6 mengikuti `docs/01` sebagai sumber otoritatif | 21 bentuk `docs/01` §3.3 (termasuk 4–5 sel), 4 rotasi dedup, soft pity pra-sampling (Classic), dual streak + cap 12/hari | Accepted |

---

## 5. Glossary

- **Tray** — tiga blok yang menunggu ditempatkan.
- **Combo** — jumlah baris/kolom yang terhapus dalam satu penempatan.
- **Streak** — jumlah penempatan berturut-turut yang menghasilkan minimal satu clear.
- **Rescue** — kesempatan melanjutkan run setelah game over, lewat rewarded ad atau koin.
- **Rewarded ad** — iklan yang ditonton sukarela untuk mendapatkan reward.
- **Interstitial** — iklan penuh layar di jeda alami (akhir run), bukan saat bermain.
- **FTUE** — First-Time User Experience, 3 run pertama yang dilindungi dari iklan.
- **ARPDAU** — Average Revenue Per Daily Active User.
- **eCPM** — effective Cost Per Mille (pendapatan per 1.000 impresi).
- **League** — liga mingguan dengan cohort 50 pemain per tier.
- **Pacer** — entri bot berlabel untuk mengisi liga saat populasi rendah.
- **Tier** — Bronze, Silver, Gold, Platinum, Diamond.
- **Replay validation** — server menjalankan ulang seed + placement untuk memverifikasi skor.

---

## 6. Disclaimer

Dokumen ini bukan nasihat hukum. Sebelum rilis, lakukan trademark search, review kebijakan Google Play/Apple App Store, dan konsultasi dengan counsel untuk privasi serta perlindungan konsumen. Semua proyeksi revenue adalah ilustrasi berbasis asumsi, bukan janji.
