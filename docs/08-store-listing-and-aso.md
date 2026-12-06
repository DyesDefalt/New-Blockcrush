# KuboSnap — Store Listing & ASO

Versi: 0.2 (`KuboSnap` / `com.kubosnap.app`, diselaraskan dengan `D-014` / `D-016` & [`14-store-readiness.md`](14-store-readiness.md))  
Dokumen terkait: [`05-safety-guardrails.md`](05-safety-guardrails.md), [`09-brand-naming-and-legal.md`](09-brand-naming-and-legal.md), [`14-store-readiness.md`](14-store-readiness.md)

---

## 1. Peringatan Merek Pesaing & Keputusan Nama (Baca Dulu)

Di Google Play sudah ada judul pesaing:
- **Block Blast!** (Hungry Studio) — pemain besar di genre ini.
- **Block Crush: Block Puzzle** (Wonderful Studio) — alasan utama working title awal dihentikan pada `D-014` / `D-016`.

**Keputusan Merek Resmi (`D-014` / `D-016`):**
- Nama resmi yang disetujui: **KuboSnap** (`com.kubosnap.app`) — 0 tabrakan ditemukan di Google Play.
- Pencarian dan pendaftaran merek formal **KuboSnap** di DJKI (Indonesia), USPTO (US), dan EUIPO (EU) tetap dilacak sebelum belanja pemasaran skala luas.

**Aturan Keras Metadata (Do NOT Use):**
- **Jangan** memakai `"Block Blast"`, `"Block Crush"`, `"Tetris"`, `"Woodoku"`, `"1010!"`, atau merek/nama developer pesaing lain di title, short description, long description, keyword, ikon, atau screenshot.
- Desain ikon dan wordmark **KuboSnap** sepenuhnya orisinal dan tidak menyerupai ikon pesaing.

---

## 2. Keputusan Nama & Variasi Judul Toko

| # | Nama / Variasi | Panjang | Status & Catatan Risiko |
|---|---|---:|---|
| 1 | **KuboSnap: Puzzle Blok** | 21 | **APPROVED (ID — `D-014`/`D-016`)** · Unik, jelas genrenya, ≤ 30 karakter |
| 2 | **KuboSnap: Block Puzzle** | 22 | **APPROVED (EN — `D-014`/`D-016`)** · Unik, jelas genrenya, ≤ 30 karakter |
| 3 | **KuboSnap** | 8 | Merek inti (opsi A/B test brand-first); 0 tabrakan Play Store; lacak pendaftaran DJKI/USPTO/EUIPO |
| — | *Do NOT Use:* `"Block Blast!"`, `"Block Crush"`, `"Crush Blocks"`, `"Blok Crush"` | — | **DITOLAK (Aturan S2 / R1)** · Risiko tinggi konflik merek & kebingungan konsumen dengan game pesaing |

**Keputusan final:** gunakan **KuboSnap: Puzzle Blok** (ID) dan **KuboSnap: Block Puzzle** (EN) untuk rilis MVP; selesaikan pengajuan merek formal **KuboSnap** (kelas Nice 9 & 41) pra-rilis publik.

---

## 3. Keyword

**Prinsip:** keyword menggambarkan genre dan kebutuhan pemain, bukan merek pesaing.

### Indonesia
- puzzle blok
- teka-teki blok
- game offline
- game gratis
- block puzzle
- game santai
- latihan otak
- grid 8x8
- blok warna
- tanpa wifi
- game puzzle tanpa waktu
- pecahkan rekor

### English
- block puzzle
- offline puzzle game
- brain puzzle
- casual puzzle
- 8x8 block puzzle
- free puzzle game
- no wifi game
- relaxing puzzle
- daily puzzle
- fair block puzzle

**Jangan pakai (Do NOT Use):** Block Blast, Block Crush, Tetris, Woodoku, 1010!, nama developer pesaing, atau klaim "paling addicting" / "100% no ads".

---

## 4. Metadata

### 4.1 Title (≤ 30 karakter)

- ID: **KuboSnap: Puzzle Blok** (21)
- EN: **KuboSnap: Block Puzzle** (22)

Alternatif A/B test brand-first (opsional saat soft launch):
- ID/EN: **KuboSnap** (8)

### 4.2 Short Description (≤ 80 karakter)

- ID: **Susun blok, bersihkan baris, pecahkan rekor di grid 8x8. Gratis & offline!** (74)
- EN: **Drag blocks, clear lines, chain combos on an 8x8 grid. Free & offline!** (70)

### 4.3 Long Description — Indonesia

```text
KuboSnap adalah puzzle blok yang simpel, memuaskan, dan adil.

Susun blok di grid 8x8. Isi satu baris atau kolom untuk meledakkannya. Buat combo dengan beberapa baris sekaligus, jaga streak tetap hidup, dan pecahkan rekormu sendiri.

MENGAPA KUBOSNAP?
• Mudah dipahami, sulit dikuasai. Tanpa timer, tanpa tekanan.
• Combo & streak yang memuaskan. Ledakkan 2, 3, atau 4 baris sekaligus.
• Daily Challenge. Tantangan baru setiap hari dengan seed yang sama untuk semua pemain.
• Liga mingguan. Naik tier dari Bronze ke Diamond dan kejar posisi teratas.
• Main offline. Cocok untuk perjalanan, antrean, atau waktu santai.
• Ringan. Tidak perlu koneksi stabil dan tidak memakan banyak penyimpanan.
• Aksesibel. Mode buta warna, reduced motion, dan pengaturan suara/getaran.

CARA MAIN
1. Seret blok ke board.
2. Isi baris atau kolom penuh untuk menghapusnya.
3. Rencanakan ruang agar blok besar tetap muat.
4. Kejar combo dan streak untuk skor lebih tinggi.

TENTANG MONETISASI
KuboSnap gratis. Iklan hanya muncul di jeda alami (akhir ronde atau menu) dan bisa dihilangkan dengan pembelian Remove Ads. Iklan berhadiah selalu opsional. Tidak ada loot box, tidak ada pay-to-win, dan tidak ada pembelian yang memengaruhi skor atau leaderboard.

TENTANG LIGA
Liga mingguan memakai kelompok kecil (50 pemain) dengan tier Bronze sampai Diamond. Peringkat hanya berasal dari skor yang divalidasi server. Saat komunitas masih kecil, beberapa lawan adalah "Pacer" — bot latihan yang selalu diberi label jelas. Pacer tidak menyamar sebagai pemain sungguhan dan akan diganti saat pemain organik bertambah.

Mainkan KuboSnap sekarang dan pecahkan rekormu.
```

**Aturan klaim liga:**
- Jika liga belum ada saat rilis, hapus bagian "TENTANG LIGA".
- Jika pacer dipakai, deskripsi wajib menyebut label pacer seperti di atas.
- Jangan menulis "jutaan pemain", "komunitas global besar", atau angka pemain yang tidak verifiable.

**Cek klaim:**
- "Daily Challenge" harus ada saat rilis; jika belum, hapus.
- "Mode buta warna" harus benar-benar ada.
- "Iklan hanya muncul di jeda alami (akhir ronde atau menu)" harus sesuai implementasi.
- Jangan menulis "tanpa iklan" karena rewarded ads ada.

### 4.4 Long Description — English

```text
KuboSnap is a simple, satisfying, and fair block puzzle.

Drag blocks onto an 8x8 grid. Fill a row or column to clear it. Chain multi-line combos, keep your streak alive, and beat your personal best.

WHY KUBOSNAP?
• Easy to learn, hard to master. No timer, no pressure.
• Satisfying combos and streaks. Clear 2, 3, or 4 lines at once.
• Daily Challenge. A new seeded puzzle every day, the same for everyone.
• Weekly League. Climb from Bronze to Diamond and chase the top spot.
• Play offline. Perfect for commutes, queues, or downtime.
• Lightweight. No constant connection required.
• Accessible. Colorblind mode, reduced motion, sound and haptic settings.

HOW TO PLAY
1. Drag a block onto the board.
2. Fill a full row or column to clear it.
3. Plan your space so bigger blocks still fit.
4. Chase combos and streaks for a higher score.

ABOUT MONETIZATION
KuboSnap is free. Ads only appear at natural breaks (end of a run or in menus) and can be removed with the Remove Ads purchase. Rewarded ads are always optional. No loot boxes, no pay-to-win, and no purchase affects your score or leaderboard.

ABOUT THE LEAGUE
The weekly league groups you with 50 players across tiers from Bronze to Diamond. Rankings come only from server-validated scores. While the community is still small, some opponents are "Pacers" — practice bots that are always clearly labeled. Pacers never pretend to be real players and are replaced as more real players join.

Play KuboSnap and beat your best.
```

**League claim rules:**
- If the league is not live at launch, remove the "ABOUT THE LEAGUE" section.
- If pacers are used, the description must disclose the label as above.
- Do not claim "millions of players" or any unverifiable community size.

---

## 5. Aset Toko

### 5.1 Screenshot (8)

| # | Caption ID | Caption EN | Visual |
|---|---|---|---|
| 1 | Susun 3 blok. Isi baris. Ledakkan! | Drag 3 blocks. Fill a line. Blast! | Board + tray, jelas |
| 2 | Combo 4 baris = skor besar | 4-line combo = big score | Momen clear + angka |
| 3 | Naik tier di Liga Mingguan | Climb the Weekly League | Layar liga + podium |
| 4 | Daily Challenge baru setiap hari | A new Daily Challenge every day | Layar daily |
| 5 | Main offline, kapan saja | Play offline, anytime | Board tanpa sinyal |
| 6 | Iklan tidak mengganggu permainan | Ads never interrupt gameplay | Diagram jeda alami |
| 7 | Colorblind mode & reduced motion | Colorblind mode & reduced motion | Settings |
| 8 | Gratis. Tanpa pay-to-win. | Free. No pay-to-win. | Board + badge |

**Aturan:**
- Screenshot harus dari build nyata, bukan mockup yang menyesatkan.
- Jangan menampilkan fitur yang belum ada.
- Jangan menampilkan UI pesaing.
- Teks besar dan terbaca di thumbnail.
- Urutan: hook → core → combo → liga → daily → offline → monetisasi jujur → aksesibilitas.
- Jika screenshot menampilkan entri pacer, label "Pacer" harus terlihat. Jangan menghapus label di edit.
- Jangan menampilkan angka pemain atau ranking global yang belum nyata.

### 5.2 Ikon

- Aset siap pakai: [`assets/kubosnap_icon_512.png`](assets/kubosnap_icon_512.png) (Play Store `512×512`) & [`assets/kubosnap_icon_1024.png`](assets/kubosnap_icon_1024.png) (master `1024×1024`) + Android adaptive icon (`mipmap-anydpi-v26/ic_launcher.xml`).
- Konsep: kubus geometris faceted orisinal KuboSnap dengan kilau snap dan kontras tinggi di latar gelap `#0D1526`.
- Terbaca jelas di `48×48` pada background terang maupun gelap; tanpa teks berlebihan.
- Tidak menyerupai ikon Block Blast atau Block Crush.

### 5.3 Feature Graphic (1024×500)

- Aset siap pakai: [`assets/kubosnap_feature_1024x500.png`](assets/kubosnap_feature_1024x500.png) (EN: *"Snap. Clear. Repeat."*) & [`assets/kubosnap_feature_id_1024x500.png`](assets/kubosnap_feature_id_1024x500.png) (ID: *"Susun. Bersihkan. Ulangi."*).
- Board 8x8 KuboSnap dengan efek line clear, partikel halus, dan wordmark KuboSnap.
- Tidak ada klaim "No Ads" atau "Addictive".

### 5.4 Video 30 Detik

| Detik | Visual | Audio |
|---|---|---|
| 0–3 | Tangan menyeret blok, snap | SFX snap + musik |
| 3–8 | Baris meledak, skor naik | Chime |
| 8–15 | Combo 4 baris, layar flash | Impact + musik naik |
| 15–20 | Liga mingguan, podium, label pacer terlihat | UI tick |
| 20–25 | Daily Challenge, tema, offline badge | Musik lembut |
| 25–30 | Logo + CTA "Unduh gratis" | End card |

Tanpa voiceover klaim berlebihan. Subtitle ID/EN.

---

## 6. Content Rating (IARC)

Jawaban yang diharapkan (sesuaikan dengan build final):
- Kekerasan: tidak.
- Darah: tidak.
- Konten seksual: tidak.
- Bahasa kasar: tidak.
- Narkoba/alkohol: tidak.
- Perjudian: tidak.
- Interaksi pengguna: tidak ada chat/DM; hanya display name + skor di leaderboard. Bukan komunikasi langsung.
- Lokasi: tidak.
- Pembelian digital: ya.
- Iklan: ya.

**Hasil yang diharapkan:** Everyone / 3+ (atau setara), dengan disclosure iklan dan IAP.

---

## 7. Data Safety (Draft)

Isi sesuai perilaku SDK final. Jangan menyalin tanpa audit.

| Kategori | Dikumpulkan | Dibagikan | Tujuan | Opsional |
|---|---|---|---|---|
| Device or other IDs (advertising ID) | Ya | Ya (ad partners) | Iklan, analitik | Ya (consent) |
| App activity (gameplay events) | Ya | Ya (analytics) | Analitik, personalisasi | Ya |
| Purchase history | Ya | Tidak | IAP | Tidak |
| Diagnostics (crash) | Ya | Ya (Crashlytics) | Stabilitas | Tidak |
| Approximate location | Mungkin (via IP ad SDK) | Ya (ad partners) | Iklan | Ya |
| Personal info (nama/email) | Tidak | Tidak | — | — |
| Display name + skor | Ya (opsional) | Ya (leaderboard publik) | Kompetisi | Ya (bisa anonim/opt-out) |
| Gameplay replay hash | Ya | Tidak | Anti-cheat | Tidak |

**Lainnya:**
- Data dienkripsi saat transit: ya.
- Pengguna bisa minta hapus data: ya.
- Data anak: tidak ada behavioral targeting; leaderboard global dibatasi untuk < 13.
- Privacy policy URL wajib.

---

## 8. Privacy Policy (Outline)

1. Identitas developer dan kontak.
2. Data yang dikumpulkan dan sumbernya.
3. Tujuan dan dasar hukum.
4. Ad partners dan consent.
5. Cookie/ID iklan.
6. Anak-anak dan COPPA/UU PDP.
7. Retensi data.
8. Hak pengguna (akses, koreksi, hapus, tarik consent).
9. Transfer internasional.
10. Keamanan.
11. Perubahan kebijakan.
12. Kontak dan jalur pengaduan.

**Catatan:** privacy policy harus cocok dengan data safety form dan perilaku SDK. Ini penyebab umum penolakan toko.

---

## 9. Review Response Template

**Positif:**
> Terima kasih sudah bermain, [nama]! Senang mendengar [fitur] cocok. Kalau ada saran, kami terbuka.

**Bug:**
> Maaf atas kendalanya. Boleh kirim versi app dan tipe perangkat ke [email]? Kami akan cek dan perbaiki di update berikutnya.

**Iklan:**
> Terima kasih masukannya. Iklan hanya muncul di jeda alami (akhir ronde atau menu) dan bisa dihilangkan lewat Remove Ads. Kami akan terus evaluasi frekuensinya.

**Pembelian:**
> Maaf atas masalah pembelian. Coba buka Settings → Restore Purchase. Jika masih gagal, kirim nomor pesanan ke [email], kami bantu.

**Fitur:**
> Terima kasih idenya! Kami catat untuk roadmap. Tidak ada janji tanggal, tetapi masukan ini membantu prioritas.

**Leaderboard / pacer:**
> Terima kasih sudah bermain. Entri berlabel "Pacer" adalah bot latihan untuk mengisi liga saat pemain masih sedikit. Mereka tidak menyamar sebagai pemain sungguhan dan akan diganti saat pemain organik bertambah.

**Skor tidak muncul:**
> Maaf atas kendalanya. Coba buka Leaderboard → Refresh; pastikan run yang dihitung adalah mode Classic. Jika masih tidak muncul, kirim versi app dan waktu submit ke [email].

**Nama tidak pantas:**
> Terima kasih laporannya. Kami akan meninjau nama tersebut dan mengambil tindakan sesuai aturan komunitas. Identitas pelapor kami rahasiakan.

**Jangan:** membalas defensif, menyalahkan pemain, atau menjanjikan fitur yang belum pasti.

---

## 10. Soft Launch Plan

1. **Closed testing** — 20–50 testers internal, fokus crash, FTUE, ads consent, purchase.
2. **Internal testing track** — build release, test sign-off.
3. **Soft launch** — Indonesia (utama), satu pasar sekunder dengan CPI rendah. Pantau D1/D7, crash, rating, ad fill, purchase.
4. **Gate** — jangan scale UA sebelum:
   - D1 ≥ 35%
   - D7 ≥ 15%
   - Crash-free ≥ 99,5%
   - Rating ≥ 4,3
   - ARPDAU baseline stabil
   - Tidak ada policy strike
   - Leaderboard participation ≥ 25%
   - Report rate < 5/1k
6. **Iterate** — ASO, FTUE, ad cap, harga. Satu perubahan besar per cohort.

---

## 11. ASO Iteration

- Uji 2–3 ikon (A/B) selama soft launch.
- Uji urutan screenshot: combo vs liga vs daily sebagai #1.
- Uji title: deskriptif vs brand-first.
- Uji caption liga: "Naik tier" vs "Bersaing dengan 50 pemain".
- Refresh keyword setiap bulan berdasarkan Search Console.
- Jangan clickbait; rating dan retensi akan turun.
- Pantau keyword yang membawa install tapi retensi rendah; buang.

---

## 12. Checklist Rilis Toko

- [x] Nama final disetujui (**KuboSnap**, `com.kubosnap.app`, `D-014` / `D-016`, 0 tabrakan Play Store).
- [ ] Pendaftaran merek formal **KuboSnap** (DJKI/USPTO/EUIPO) pra-rilis publik.
- [x] Tidak ada merek pesaing di metadata.
- [x] Deskripsi sesuai fitur ([`14-store-readiness.md`](14-store-readiness.md) §1).
- [ ] Screenshot dari build nyata (8 capture RC build dengan label Pacer utuh).
- [x] Ikon orisinal (`docs/assets/kubosnap_icon_512.png` & `kubosnap_icon_1024.png`).
- [x] Feature graphic orisinal (`docs/assets/kubosnap_feature_1024x500.png` & `kubosnap_feature_id_1024x500.png`).
- [ ] Content rating terisi.
- [ ] Data safety cocok dengan SDK.
- [ ] Privacy policy URL aktif.
- [ ] IAP dan ads dideklarasikan.
- [ ] Test ads tidak muncul.
- [ ] Build signed dan diuji.
- [ ] Review response siap.
- [ ] Rollback plan siap.
- [ ] Deskripsi menyebut liga dan pacer (jika dipakai).
- [ ] Screenshot liga menampilkan label pacer.
- [ ] Tidak ada klaim jumlah pemain yang tidak verifiable.
- [ ] Data safety mencantumkan display name dan skor.
