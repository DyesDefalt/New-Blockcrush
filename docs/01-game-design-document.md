# KuboSnap — Game Design Document (GDD)

Versi: 0.2 (diselaraskan dengan `D-014` / `D-016`)  
Brand / Package: **KuboSnap** (`com.kubosnap.app`)  
Status: draft untuk divalidasi lewat prototipe dan playtest  
Dokumen terkait: [`02-monetization-and-economy.md`](02-monetization-and-economy.md), [`05-safety-guardrails.md`](05-safety-guardrails.md), [`06-technical-spec.md`](06-technical-spec.md)

---

## 1. Visi & Positioning

**Visi.** Game puzzle blok yang memuaskan dalam 30 detik pertama, adil dalam 30 menit pertama, dan tetap layak dimainkan setelah 30 hari — tanpa perlu membayar untuk menang.

**Positioning.** "Puzzle blok yang menghargai waktumu." Fokus pada feel, kejelasan aturan, dan sesi pendek yang memuaskan. Bukan game dengan energy gate, bukan gacha, bukan iklan yang menyerang.

**Target pemain.**
- Kasual 13–55 tahun, memainkan game saat commute, istirahat, atau sebelum tidur.
- Menyukai puzzle tanpa tekanan waktu, ingin "satu ronde lagi" karena penasaran, bukan karena takut kehilangan streak.
- Indonesia sebagai pasar awal, dengan UI Bahasa Indonesia dan Inggris.

**Platform & sesi.**
- Android first (API 26+), iOS menyusul.
- Portrait, satu tangan, offline-first.
- Panjang sesi target 4–8 menit; 3–5 sesi per hari untuk pemain retained.

**Pillars.**
1. **Crush yang memuaskan.** Setiap penempatan dan clear harus terasa enak: snap, cahaya, suara, haptic.
2. **Mastery yang adil.** Kalah karena keputusan sendiri, bukan karena RNG yang curang atau tawaran bayar.
3. **Progres kecil setiap hari.** Daily challenge, misi, koleksi — cukup untuk alasan kembali, tidak sampai mengikat.
4. **Hemat waktu & data.** Ringan, offline, tanpa loading panjang, tanpa akun wajib.

---

## 2. Core Loop

**Micro loop (2–8 detik).**
Lihat tray → pilih blok → drag → preview valid/invalid → lepas → snap → clear baris/kolom → combo/streak → skor naik → tray refill.

**Meso loop (3–8 menit).**
Run dimulai → 3 blok → keputusan penempatan → clear → skor membesar → ruang menipis → game over → hasil + reward → "main lagi" atau kembali ke menu.

**Macro loop (harian/mingguan).**
Daily challenge → streak → misi → koin → buka tema/achievement → kejar personal best → event mingguan.

**Loop finansial (opsional, tidak mengganggu loop inti).**
Rewarded ad untuk rescue/double coin → interstitial di akhir run dengan cap → beli Remove Ads atau kosmetik.

---

## 3. Mekanik Inti

### 3.1 Aturan dasar

| Aturan | Nilai |
|---|---|
| Ukuran board | 8 × 8 = 64 sel |
| Blok di tray | 3 |
| Rotasi blok | Tidak ada (keputusan desain, mengurangi friksi) |
| Penempatan | Blok harus masuk seluruhnya, tidak tumpang tindih, tidak keluar board |
| Refill tray | Setelah ketiga blok ditempatkan |
| Clear | Baris atau kolom penuh (8 sel) |
| Game over | Tidak ada satu pun blok di tray yang bisa ditempatkan |
| Rescue | Maksimal 1× per run, lewat rewarded ad atau 250 koin |
| Timer | Tidak ada di Classic; Daily Challenge juga tanpa timer |

**Alasan tanpa rotasi.** Rotasi menambah beban kognitif dan membuat sesi terasa seperti kerja. Tanpa rotasi, keputusan tetap dalam (di mana menempatkan), dan kontrol satu tangan lebih nyaman. Ini juga membuat generator lebih mudah diuji.

**Alasan tanpa timer.** Target audiens memakai game untuk relaksasi. Tekanan waktu dipindahkan ke tekanan ruang (board penuh), yang lebih adil dan bisa dikelola.

### 3.2 State machine run

```
IDLE → RUN_START → AWAIT_PLACEMENT → PLACING → RESOLVING
                                          ↓
                                   TRAY_EMPTY? ── no ──→ AWAIT_PLACEMENT
                                          │ yes
                                          ↓
                                     REFILL_TRAY
                                          ↓
                              ANY_PLACEMENT_AVAILABLE?
                                   │ yes        │ no
                                   ↓            ↓
                              AWAIT_PLACEMENT   RUN_OVER
                                                   ↓
                                            RESCUE_OFFER
                                              │ accept      │ decline
                                              ↓             ↓
                                          RESCUE → RUN   RESULT
```

**Aturan transisi penting.**
- `PLACING` boleh dibatalkan dengan drag keluar board; blok kembali ke tray.
- Selama animasi `RESOLVING`, input placement dikunci (mencegah double placement).
- Pause saat `PLACING` menyimpan posisi drag? Tidak; drag dibatalkan dan blok kembali ke tray.
- `RUN_OVER` baru dievaluasi setelah tray refill dan animasi selesai.
- Rescue hanya ditawarkan jika `score ≥ 500` dan belum pernah rescue di run ini.

### 3.3 Kumpulan blok

Blok didefinisikan sebagai himpunan offset sel. Rotasi dan mirror dibuat otomatis saat build, lalu dideduplikasi. Bobot di bawah adalah **bobot relatif** dan dinormalisasi otomatis oleh generator.

| ID | Bentuk | Sel | Rotasi | Bobot A (0–2.499) | Bobot B (2.500–9.999) | Bobot C (10.000+) |
|---|---|---|---|---|---|---|
| I1 | 1×1 | 1 | 1 | 40 | 20 | 10 |
| I2 | 1×2 | 2 | 2 | 110 | 70 | 50 |
| I3 | 1×3 | 3 | 2 | 100 | 90 | 70 |
| I4 | 1×4 | 4 | 2 | 55 | 70 | 80 |
| I5 | 1×5 | 5 | 2 | 30 | 40 | 60 |
| O2 | 2×2 | 4 | 1 | 100 | 80 | 50 |
| O3 | 3×3 | 9 | 1 | 5 | 10 | 30 |
| L3 | sudut 3 sel | 3 | 4 | 110 | 80 | 50 |
| L4 | L tetromino | 4 | 4 | 45 | 55 | 55 |
| J4 | mirror L4 | 4 | 4 | 45 | 55 | 55 |
| T4 | T tetromino | 4 | 4 | 45 | 50 | 50 |
| S4 | S tetromino | 4 | 2 | 35 | 40 | 40 |
| Z4 | Z tetromino | 4 | 2 | 35 | 40 | 40 |
| R23 | persegi 2×3 | 6 | 2 | 60 | 60 | 80 |
| P5 | plus | 5 | 1 | 10 | 40 | 60 |
| C5 | sudut 3×3 (5 sel) | 5 | 4 | 20 | 45 | 70 |
| U5 | U | 5 | 4 | 15 | 35 | 55 |
| V5 | V | 5 | 4 | 25 | 45 | 60 |
| W5 | W | 5 | 4 | 10 | 30 | 50 |
| L5 | L panjang (4+1) | 5 | 4 | 20 | 50 | 70 |
| T5 | T berekor | 5 | 4 | 15 | 35 | 55 |

**Catatan implementasi.**
- Mirror hanya dipakai jika bentuknya benar-benar berbeda setelah rotasi; jika tidak, deduplikasi.
- Blok 9 sel (O3) sengaja langka di awal karena langsung memakan ruang besar.
- Blok 5 sel mulai relevan setelah skor 2.500 agar early game tidak terlalu kejam.
- Warna blok dipilih dari palet 6 warna; warna tidak memengaruhi aturan, hanya kosmetik.

### 3.4 Generator blok & keadilan RNG

Tujuan: cukup sulit untuk menantang, tetapi tidak pernah memberi tray yang mustahil.

**Algoritma wajib.**
1. Tentukan tier bobot berdasarkan skor (`A`, `B`, `C`, atau interpolasi linear di antara tier).
2. Ambil 3 blok secara weighted random **dengan replacement**.
3. Tolak tray jika:
   - ketiga blok identik;
   - tidak ada satu pun blok yang bisa ditempatkan di board saat ini.
4. Ulangi maksimal 20 kali. Jika tetap gagal, pilih satu blok yang pasti bisa ditempatkan (cari dari daftar bentuk, urutkan dari yang paling kecil) dan isi sisa tray secara acak.
5. Terapkan **soft pity**: jika 4 penempatan terakhir tidak menghasilkan clear, bobot I2, I3, L3, dan O2 dikali 1.2 (maksimal 3 kali berturut-turut). Ini bukan jaminan clear, hanya bantuan halus.

**Yang dilarang.**
- Tidak boleh ada "rubber-banding" yang membuat blok besar muncul tepat saat pemain hampir kalah, kecuali lewat aturan soft pity yang terdokumentasi.
- Tidak boleh mengurangi peluang blok yang dibutuhkan hanya untuk memicu rescue berbayar.
- Tidak boleh mengubah RNG berdasarkan status pembayaran pemain.

**Daily Challenge.** Seed = `SHA256("kubosnap-v1:" + YYYY-MM-DD)` (UTC+7). Semua pemain mendapat urutan tray yang sama. Tidak ada soft pity yang bergantung pada performa; hanya aturan placeable yang sama. Simpan seed dan urutan penempatan untuk replay/verifikasi.

### 3.5 Scoring

```
lines        = jumlah baris + kolom yang penuh setelah penempatan
cellsCleared = jumlah sel unik yang terhapus (irisan baris/kolom dihitung sekali)
base         = 10 * cellsCleared
comboMult    = 1 + 0.5 * (lines - 1)          // 1 line = 1.0; 2 = 1.5; 3 = 2.0
streakCount  = streak sebelumnya + 1 jika lines > 0, else 0
streakMult   = min(1 + 0.1 * (streakCount - 1), 3.0)
perfectBonus = 300 jika board kosong setelah clear
gain         = round(base * comboMult * streakMult) + perfectBonus
```

**Contoh.**

| Kejadian | cellsCleared | base | comboMult | streakMult | Gain |
|---|---:|---:|---:|---:|---:|
| 1 baris, streak pertama | 8 | 80 | 1.0 | 1.0 | 80 |
| 2 baris bersamaan, streak pertama | 15 | 150 | 1.5 | 1.0 | 225 |
| 3 baris bersamaan, streak ke-3 | 22 | 220 | 2.0 | 1.2 | 528 |
| 4 baris bersamaan, streak ke-6 | 28 | 280 | 2.5 | 1.5 | 1.050 |
| Clear + board kosong | 8 | 80 | 1.0 | 1.0 | 380 |

**Aturan tampilan.**
- Skor naik dengan animasi count-up 250 ms; angka harus tetap terbaca (tabular numerals).
- Combo dan streak ditampilkan terpisah: "COMBO ×3" dan "STREAK 6".
- Personal best ditampilkan sebagai garis tipis di progress bar skor, bukan popup yang mengganggu.

### 3.6 Rescue

- Muncul setelah game over, dengan dua opsi: **tonton iklan** atau **250 koin**.
- Efek: hapus semua blok di dua baris dengan okupansi tertinggi (ties: baris paling bawah), lalu isi ulang tray dengan jaminan minimal satu blok bisa ditempatkan.
- Skor tidak dikurangi; rescue tidak menambah skor.
- Maksimal 1× per run. Jika pemain menolak, langsung ke layar hasil.
- Jika `score < 500`, rescue tidak ditawarkan (mencegah exploit run instan).
- Tidak ada tawaran rescue berulang dengan harga meningkat. Tidak ada "rescue spesial" yang hanya bisa dibeli dengan uang.

---

## 4. Mode Permainan

| Mode | Status | Tujuan | Aturan khusus | Monetisasi |
|---|---|---|---|---|
| **Classic Endless** | MVP | Skor setinggi mungkin | Tanpa timer, rescue 1× | Interstitial di akhir run, rewarded rescue |
| **Daily Challenge** | MVP | Skor tertinggi pada seed harian | 1 percobaan scored/hari; practice tak terbatas tanpa reward | Rewarded retry (opsional), tanpa interstitial di dalam challenge |
| **Journey** | Post-MVP | 100 level dengan objektif | Moves terbatas / target skor / clear warna tertentu | Interstitial antar level, rewarded hint |
| **Zen** | Post-MVP | Relaksasi tanpa game over | Board auto-clear saat penuh? Tidak; cukup tanpa skor | Tanpa iklan, mungkin fitur premium |

**Daily Challenge detail.**
- Satu attempt scored per hari (reset 00:00 UTC+7).
- Practice mode memakai seed yang sama tetapi tidak masuk leaderboard dan tidak memberi koin.
- Reward: 100 koin jika skor ≥ 1.000; +50 jika masuk top 50% leaderboard harian.
- Streak harian dihitung dari penyelesaian Daily Challenge, bukan dari membuka aplikasi.
- Leaderboard menampilkan 100 teratas + persentil pemain; tidak menampilkan iklan di dalam papan skor.

### 4.1 Weekly League & Leaderboard

- Liga mingguan berjalan **Senin 00:00 – Minggu 23:59 WIB**; cohort **50 pemain** per tier (Bronze–Diamond).
- Skor liga = **skor terbaik satu run** selama season, bukan akumulasi.
- Top 10 promosi, bottom 10 degradasi (kecuali Bronze).
- Hadiah: koin + badge + kosmetik; tanpa keuntungan gameplay.
- Daily Challenge punya leaderboard harian terpisah; Friends leaderboard opt-in via Play Games.
- **Pacer:** entri bot berlabel "Pacer" untuk mengisi liga saat populasi rendah. Tidak menyamar sebagai manusia, tidak memakai nama/foto orang nyata, dan dihapus bertahap saat pemain organik cukup.
- Detail teknis, anti-cheat, dan lifecycle pacer: [`10-leaderboard-and-competitive.md`](10-leaderboard-and-competitive.md).

**Aturan kompetisi.**
- Tidak ada chat/DM; hanya nama + skor.
- Pemain bisa opt-out dan tampil anonim.
- Ranking divalidasi server; replay validation untuk top 10.
- Tidak ada pembelian yang memengaruhi peringkat.

---

## 5. Difficulty & Fairness

**Kurva kesulitan.**
- Skor 0–2.499: tier A. Board terasa lapang, banyak blok kecil, pemain belajar combo.
- Skor 2.500–9.999: transisi ke tier B. Blok 5 sel dan persegi 2×3 mulai sering.
- Skor 10.000+: tier C. Blok besar dan bentuk canggung lebih sering, tetapi selalu ada jalan keluar yang valid.
- Setelah 50.000: bobot berhenti berubah. Kesulitan datang dari akumulasi keputusan pemain, bukan eskalasi tanpa batas.

**Jaminan keadilan.**
- Tray tidak pernah mustahil saat diberikan.
- Tidak ada blok yang "dipaksa" muncul untuk mengakhiri run.
- Rescue selalu menawarkan alternatif koin (yang bisa didapat gratis), bukan hanya uang.
- Daily Challenge menggunakan seed yang sama untuk semua orang.
- Semua formula dan bobot dapat diaudit di kode dan diuji dengan simulasi Monte Carlo.

**Metrik simulasi yang harus diukur sebelum tuning final.**
- Rata-rata panjang run (jumlah penempatan) per tier.
- Persentase run yang berakhir dalam < 10 penempatan.
- Rata-rata skor per 1.000 simulasi.
- Frekuensi tray tanpa solusi (harus 0% setelah algoritma).
- Distribusi combo (1, 2, 3, 4+ baris).
- Efek soft pity terhadap panjang run (target: +5–10%, bukan +50%).

---

## 6. Game Feel / Juice

Prinsip: respons instan (< 50 ms), animasi singkat (80–300 ms), dan selalu ada opsi reduced motion.

| Momen | Visual | Audio | Haptic | Durasi |
|---|---|---|---|---|
| Angkat blok | Scale 1.08, shadow naik | Tick lembut | Light | 80 ms |
| Drag | Blok mengikuti jari dengan offset 48 dp di atas jari | — | — | Real-time |
| Preview valid | Ghost 35% opacity, outline hijau lembut | — | — | Real-time |
| Preview invalid | Outline merah, blok sedikit transparan | Tick rendah | — | Real-time |
| Snap | Scale bounce 1.0 → 0.96 → 1.0 | "Thock" pendek | Light | 90 ms |
| Invalid drop | Shake 3×, tint merah | Buzz rendah | Medium | 140 ms |
| Clear 1 baris | Flash putih, sel menyusut | Chime | Medium | 180 ms |
| Clear 2+ baris | Flash + particle burst + screen pulse 1.02 | Chime naik 2 semitone per baris | Medium | 220 ms |
| Combo ×3+ | Teks pop, warna emas, slow-mo 60 ms | Impact | Heavy | 260 ms |
| Perfect clear | Confetti, board bersinar, teks "PERFECT" | Fanfare pendek | Heavy | 420 ms |
| Game over | Board desaturasi, panel slide-up | Downer lembut | — | 300 ms |
| New best | Confetti kecil, badge "NEW BEST" | Sparkle | Light | 500 ms |

**Aturan performa feel.**
- Tidak boleh ada animasi yang memblokir input lebih dari 300 ms.
- Particle di-pool; maksimal 120 partikel aktif.
- Screen shake maksimal 4 px dan bisa dimatikan.
- Saat reduced motion: matikan shake, particle, dan slow-mo; pertahankan flash warna dan perubahan skor.
- Haptic mengikuti setelan sistem dan toggle in-app.

---

## 7. Meta Progression

**XP & level.**
- `xpGain = floor(score / 50) + (lines * 2) + (perfectClear ? 50 : 0)`.
- `xpToNext(level) = 500 + 250 * level`.
- Level memberi koin dan unlock tema; tidak memberi keuntungan gameplay.

**Koin (soft currency).**
- Sumber: akhir run (`floor(score / 100)`, cap 50), Daily Challenge (100), misi harian (30–80), achievement (100–500), rewarded ad (50–100).
- Sink: rescue (250), tema (2.000–4.000), variasi partikel (500–1.500).
- Tidak ada koin yang bisa membeli keuntungan skor, blok tertentu, atau posisi leaderboard.

**Tema kosmetik (MVP: 4).**
- Classic (default), Sunset, Neon, Monochrome (colorblind-safe, gratis).
- Tema mengubah palet blok, background, dan partikel; tidak mengubah bentuk atau aturan.
- Mode buta warna adalah setting gratis dan terpisah; aksesibilitas tidak dijual.

**Achievement (contoh 12 dari 20).**
- Clear 100 baris total.
- Mencapai combo ×4.
- Mencapai streak 10.
- Perfect clear pertama.
- Skor 10.000 / 25.000 / 50.000.
- Menyelesaikan 7 Daily Challenge berturut-turut.
- Memainkan 50 run.
- Membuka semua tema.
- Rescue pertama.
- Menang tanpa rescue di 10 run berturut-turut.
- Mencapai skor 5.000 dalam satu run tanpa rescue.

**Daily streak.**
- Diukur dari Daily Challenge yang diselesaikan, bukan sekadar membuka app.
- Hadiah hari 1–7: 25, 50, 75, 100, 150, 200, 300 koin + trial tema 24 jam.
- Satu "Grace Token" per bulan melindungi satu hari yang terlewat. Tidak dijual dengan uang.
- Tidak ada notifikasi menakut-nakuti ("streak kamu akan hilang!"). Notifikasi hanya mengingatkan bahwa challenge baru tersedia.

---

## 8. UI/UX & Onboarding

**Prinsip.**
- Satu tangan, jempol sebagai input utama.
- Tidak ada teks di tengah gameplay kecuali combo dan skor.
- Tombol minimal 48×48 dp; jarak antar tombol minimal 8 dp.
- Animasi transisi layar maksimal 250 ms.
- Warna tidak pernah menjadi satu-satunya pembeda status (gunakan ikon/pattern).

**Daftar layar MVP.**
1. Splash / boot (maksimal 1,5 detik, tanpa iklan).
2. Home: tombol Play, Daily, Shop, Settings; personal best; streak.
3. Game: board, tray, skor, combo, pause.
4. Pause: resume, restart, sound/haptic toggle, quit.
5. Result: skor, best, koin, rescue (jika relevan), play again, home.
6. Daily Challenge intro + result + leaderboard.
7. Shop: Remove Ads, koin, tema.
8. Settings: audio, haptic, reduced motion, colorblind mode, bahasa, privacy, restore purchase.
9. Privacy/consent (UMP) dan privacy policy link.

**FTUE (First-Time User Experience).**
- Layar 1: "Seret blok ke board. Isi satu baris atau kolom untuk meledakkannya." Animasi 3 detik.
- Layar 2: praktik dengan 3 blok yang dijamin bisa clear; tidak ada skor.
- Layar 3: "Combo = beberapa baris sekaligus. Streak = clear berturut-turut." Demonstrasi singkat.
- Setelah itu langsung ke run pertama. Tidak ada popup beli, tidak ada iklan, tidak ada rating prompt.
- Tiga run pertama bebas interstitial. Rewarded ad hanya muncul sebagai opsi setelah run pertama selesai, dengan label jelas.

**Aksesibilitas.**
- Mode buta warna: palet + simbol bentuk pada blok.
- Reduced motion: tanpa shake/particle/slow-mo.
- Skala teks 100–150%.
- Getaran dan suara bisa dimatikan terpisah.
- Dukungan screen reader untuk menu (board dijelaskan lewat ringkasan tekstual: jumlah sel kosong, baris terisi, blok di tray).
- Tidak ada Quick Time Event atau gesture yang membutuhkan presisi ekstrem.

**Lokalisasi.**
- ID dan EN di MVP; string dipisah dari kode.
- Hindari teks dalam gambar.
- Format angka mengikuti locale (pemisah ribuan).

---

## 9. Audio

- Musik loop 60–90 detik, dua lapis: base dan intensitas (naik saat streak ≥ 5).
- SFX pendek (< 300 ms), tidak clipping, loudness -16 LUFS untuk musik, -12 LUFS untuk SFX.
- Semua aset audio original atau berlisensi jelas; simpan provenance di `docs/09`.
- Tidak memaksa audio saat mode senyap; hormati setelan sistem dan toggle in-app.
- Tidak ada audio jumpscare atau suara yang dibuat untuk memicu kecemasan.

---

## 10. KPI & Telemetry

**North Star (usulan).** Jumlah pemain yang menyelesaikan minimal satu Daily Challenge per minggu dan kembali minggu berikutnya.

| Metrik | Target awal (hipotesis) | Guardrail |
|---|---|---|
| D1 retention | 35–45% | Jangan turun > 3 pp setelah perubahan monetisasi |
| D7 retention | 15–20% | Pantau per cohort |
| D30 retention | 6–8% | Tidak dipaksa lewat notifikasi |
| Session length | 4–8 menit | > 15 menit patut diaudit (indikasi loop terlalu memaksa) |
| Sessions/day | 3–5 | Bukan target yang dikejar dengan notifikasi |
| Run completion | ≥ 85% run berakhir normal (bukan crash) | Crash-free ≥ 99,5% |
| Interstitial impressions/DAU | 1,5–2,5 | Interstitial ≤ 1 per 3 menit, ≤ 6/hari |
| Total ad impressions/DAU | 3,0–5,0 | Termasuk rewarded & banner; pantau ad fatigue |
| Rewarded opt-in | 25–45% eligible users | Tidak boleh menurunkan reward inti |
| IAP conversion | 0,5–1,5% | Remove Ads adalah produk utama |
| Rating toko | ≥ 4,3 | Ulasan soal iklan < 5% |
| Leaderboard participation | ≥ 35% DAU punya ranked run | Jangan paksa; tetap opsional |
| Leaderboard view rate | ≥ 25% DAU membuka liga | Pantau bersama D7 |
| Report rate | < 5 per 1.000 pemain | Audit jika naik |
| Pacer ratio | Menurun ke 0 | Label pacer wajib |

**Event analytics minimum.**
`app_open`, `session_start`, `ftue_step`, `run_start`, `piece_placed`, `line_clear`, `combo`, `run_end`, `rescue_offer`, `rescue_accept`, `ad_request`, `ad_impression`, `ad_reward`, `iap_view`, `iap_purchase`, `daily_start`, `daily_complete`, `streak_update`, `setting_change`, `leaderboard_view`, `leaderboard_submit`, `leaderboard_rank`, `pacer_impression`, `pacer_replaced`, `report_player`, `error`.

Untuk leaderboard, sertakan `season_id`, `tier`, `rank_bucket` (1–3, 4–10, 11–40, 41–50), dan `is_bot` (tanpa mengidentifikasi siapa pun). Jangan kirim display name ke analytics.

Setiap event wajib punya: `session_id`, `run_id`, `app_version`, `platform`, `locale`, `is_online`, dan `consent_state`. Tanpa PII.

---

## 11. Anti-Patterns (Dilarang)

- Energy system yang menghentikan permainan.
- Loot box, gacha, atau reward acak berbayar.
- Iklan yang muncul di tengah run atau menutupi board.
- Fake close button, countdown palsu, atau "hadiah terbatas" yang tidak benar.
- Pay-to-win: blok lebih baik, skor lebih tinggi, atau leaderboard yang bisa dibeli.
- Difficulty spike yang dirancang untuk menjual rescue.
- Notifikasi spam atau pesan bersalah ("kami merindukanmu").
- Meminta rating di tengah run atau setelah gagal.
- Menyembunyikan harga, mata uang ganda yang membingungkan, atau biaya berulang tanpa konfirmasi.
- Menargetkan anak-anak dengan iklan personal atau pembelian.
- Leaderboard palsu yang menyembunyikan bot/pacer atau memakai nama/foto orang nyata.
- Menjual peringkat, boost skor, atau "slot leaderboard".
- Ranking yang menampilkan status online palsu, chat, atau pressure sosial.
- Menampilkan pacer di Friends leaderboard atau mengirim notifikasi "temanmu mengalahkanmu".

---

## 12. Pertanyaan Terbuka

1. Apakah perlu mode Journey di 3 bulan pertama, atau fokus Classic + Daily dulu? (Rekomendasi: fokus MVP.)
2. Apakah blok 3×3 (9 sel) terlalu kejam untuk tier C? (Validasi lewat simulasi.)
3. Apakah cohort 50 pemain cocok untuk populasi awal, atau perlu 30? (Uji di soft launch.)
4. Apakah pacer statis per season atau perlu bergerak? (Rekomendasi: statis, agar tidak manipulatif.)
5. Apakah Friends leaderboard perlu di MVP? (Rekomendasi: post-MVP.)
6. Apakah hadiah liga perlu badge musiman atau cukup koin? (Mulai koin + badge.)
7. Apakah rescue 250 koin terlalu murah atau mahal? (Uji dengan ekonomi.)
8. Apakah perlu akun/login? (Rekomendasi: tidak untuk MVP; cloud save opsional lewat Play Games.)
9. ~~Nama working title awal perlu diganti?~~ **Terselesaikan (`D-014` / `D-016`):** Nama merek resmi yang disetujui adalah **KuboSnap** (`com.kubosnap.app`). Lihat [`09-brand-naming-and-legal.md`](09-brand-naming-and-legal.md).
