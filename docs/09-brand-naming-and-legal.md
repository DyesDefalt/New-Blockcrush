# KuboSnap — Brand, Naming & Legal

Versi: 0.2 (`D-014` / `D-016`)  
**Keputusan Nama Resmi:** **APPROVED — KuboSnap (`com.kubosnap.app`)** (`D-014` / `D-016`)  
Dokumen ini bukan nasihat hukum. Gunakan sebagai checklist untuk dibawa ke counsel.

Dokumen terkait: [`05-safety-guardrails.md`](05-safety-guardrails.md), [`08-store-listing-and-aso.md`](08-store-listing-and-aso.md), [`14-store-readiness.md`](14-store-readiness.md)

---

## 1. Ringkasan Risiko

| Risiko | Tingkat | Catatan |
|---|---|---|
| Konflik working title awal (`D-006`) dengan "Block Crush: Block Puzzle" | **Terselesaikan (`D-014`/`D-016`)** | Working title awal dihentikan penuh; rilis menggunakan merek resmi **KuboSnap** (`com.kubosnap.app`, 0 tabrakan Play Store) |
| Nama "Block Blast!" milik Hungry Studio | Tinggi (Guardrail S2) | Jangan dipakai di metadata, kode, atau marketing |
| Pendaftaran merek formal **KuboSnap** | Sedang (Pra-Rilis) | Ajukan search & registrasi formal DJKI/USPTO/EUIPO (Nice Kelas 9 & 41) sebelum belanja marketing besar |
| UI/art terlalu mirip game lain | Rendah (Terkontrol) | Mekanik boleh, ekspresi tidak; 100% visual & audio orisinal KuboSnap (§14) |
| Aset AI tanpa lisensi jelas | Rendah (Terkontrol) | Semua aset studio brand KuboSnap memiliki log provenance & review manusia (§6 & §14) |
| Klaim "no ads" menyesatkan | Sedang | Rewarded ads tetap ada; copy toko & Settings transparan |
| Data safety tidak cocok dengan SDK | Sedang | Penyebab umum penolakan; selaras dengan [`14-store-readiness.md`](14-store-readiness.md) §4 |
| Musik/font tanpa lisensi komersial | Rendah (Terkontrol) | Audio 100% prosedural internal; font OS/Apache-2.0; 0 GPL/AGPL (§14) |

---

## 2. Analisis Nama & Keputusan Final

### 2.1 Fakta & Latar Belakang Historis (`D-006` → `D-014` / `D-016`)

- "Block Blast!" adalah game puzzle blok populer dari Hungry Studio.
- "Block Crush: Block Puzzle" adalah game lain dari Wonderful Studio yang sudah ada di Google Play (ditemukan 8+ aplikasi menggunakan frasa "Block Crush").
- Working title awal proyek (`D-006`, telah dicabut oleh `D-014` / `D-016`) secara fonetik terlalu dekat dengan "Block Crush" sehingga menimbulkan risiko kebingungan konsumen.
- **Keputusan Resmi (`D-014` / `D-016`):** Proyek telah resmi di-rebrand penuh ke **KuboSnap** (`com.kubosnap.app`) di seluruh kode, salt seed harian (`"kubosnap-v1:"`), aset visual, dan dokumentasi.

### 2.2 Implikasi Kebijakan

- Google Play dapat menolak metadata jika dianggap menyesatkan atau melanggar hak merek.
- Pemilik merek dapat mengajukan complain/takedown.
- Menggunakan nama orisinal **KuboSnap** mempermudah pembangunan brand, meminimalkan risiko sengketa merek, dan menghindari biaya rebrand pasca-launch.

### 2.3 Keputusan Nama & Opsi yang Dievaluasi

| Opsi | Kelebihan | Kekurangan | Keputusan |
|---|---|---|---|
| **KuboSnap** (`com.kubosnap.app`) | 100% orisinal, 0 tabrakan Play Store, mudah diingat lintas ID/EN, selaras identitas kubus geometris | Perlu brand building & registrasi formal DJKI/USPTO/EUIPO | **APPROVED (`D-014` / `D-016`)** |
| Pertahankan working title awal (`D-006`) | Nama lama di brief awal | Risiko konflik sangat tinggi dengan "Block Crush" | **Ditolak / Superseded (`D-014`/`D-016`)** |
| Variasi ejaan lokal dari working title | Sedikit lebih unik | Masih terlalu dekat secara fonetik dengan "Block Crush" | **Ditolak (`D-014`/`D-016`)** |
| "Kubik Crush" | Jauh dari "Block" | Masih membawa kata generik "Crush" | **Ditolak** (dipilih **KuboSnap**) |

### 2.4 Rencana Pencarian & Registrasi Merek Formal (**KuboSnap**)

1. **DJKI** (Direktorat Jenderal Kekayaan Intelektual) — kelas Nice 9 (perangkat lunak/game) dan 41 (hiburan).
2. **USPTO TESS** — kelas 9/41.
3. **EUIPO eSearch** — kelas 9/41.
4. **WIPO Global Brand Database**.
5. **Google Play / App Store** — cek nama dan ikon (*Play Store dicek: 0 tabrakan untuk `KuboSnap`*).
6. **Domain** — `kubosnap.app`, `.com`, `.id`; handle sosial.
7. **Common law** — cari penggunaan sebelumnya di komunitas/game.

**Keputusan:** jika ada merek terdaftar yang identik/mirip di kelas 9/41, konsultasikan dengan counsel sebelum rilis komersial luas.

### 2.5 Nama Paket

- **Aktif (`D-014` / `D-016`):** **`com.kubosnap.app`** (unik, konsisten dengan merek resmi, 0 tabrakan Play Store).
- Jangan memakai `com.block.*`, `com.blockblast.*`, atau pola apa pun yang menyerupai game pesaing.
- Nama paket tidak terlihat pemain, tetapi bisa menjadi bukti itikad buruk jika menyerupai pesaing.

---

## 3. Identitas Visual

**Prinsip:** original, distintif, dan tidak mengandalkan kemiripan dengan pesaing.

- Logo: wordmark + ikon blok dengan retakan/ledakan; bukan tiruan ikon Block Blast/Block Crush.
- Palet: pilih kombinasi yang tidak identik dengan pesaing; uji colorblind.
- UI: layout, tombol, dan animasi original. Jangan meniru screenshot pesaing.
- Audio: original atau berlisensi; jangan memakai SFX yang sama.
- Screenshot: dari build nyata; jangan menjiplak komposisi pesaing.

**Trade dress:** kombinasi warna, bentuk blok, dan layout bisa menjadi identitas. Pastikan kombinasi keseluruhan terasa berbeda, bukan hanya satu elemen.

---

## 4. Hak Cipta: Mekanik vs Ekspresi

**Yang tidak dilindungi hak cipta (umumnya):**
- Ide game puzzle blok.
- Aturan grid 8x8, drag-and-drop, clear baris/kolom.
- Mekanik combo/streak secara konsep.

**Yang dilindungi:**
- Kode sumber.
- Aset seni, animasi, suara, musik.
- UI dan layout yang ekspresif.
- Level data yang dirancang.
- Nama/merek, logo, trade dress.
- Copy deskripsi toko.

**Aturan praktis:**
- Boleh mempelajari genre dan benchmark.
- Jangan menyalin aset, kode, level, atau tampilan.
- Jangan memakai nama/ikon yang membingungkan.
- Dokumentasikan proses desain original.

---

## 5. Lisensi Aset

**Wajib dicatat untuk setiap aset:**

| Field | Contoh |
|---|---|
| Nama aset | `block_snap_01.wav` |
| Sumber | Fiverr / Unity Asset Store / AI tool |
| Pembuat | Nama/username |
| Lisensi | Royalty-free, commercial, perpetual |
| Tanggal | YYYY-MM-DD |
| Bukti | Invoice, screenshot lisensi, link |
| Batasan | Tidak untuk NFT, tidak untuk redistribusi |

**Jenis lisensi:**
- **Commission/work-for-hire:** pastikan ada klausa IP assignment.
- **Stock:** cek commercial use, territory, platform, dan larangan redistribusi.
- **Font:** OFL/commercial; jangan redistribusi file font.
- **Musik/SFX:** cek streaming/game use, monetization, dan attribution.
- **Open source:** MIT/BSD/Apache dengan notices; hindari GPL/AGPL di produk proprietary tanpa review.
- **Unity Asset Store:** cek EULA; biasanya boleh di game, tidak boleh redistribusi sebagai aset.

**Jangan:** memakai aset dari Google Images, Pinterest, TikTok, atau rip dari game lain.

---

## 6. Aset AI

**Diizinkan jika:**
- Tool mengizinkan penggunaan komersial.
- Tidak meniru gaya artis hidup secara spesifik.
- Tidak mengandung karakter/merek terkenal.
- Ada review manusia.
- Ada provenance (prompt, tool, tanggal).

**Dilarang:**
- Meminta "in the style of [living artist]".
- Membuat karakter yang menyerupai IP terkenal.
- Memakai output yang jelas mengandung logo/merek.
- Mengklaim sebagai karya manusia jika diminta hukum.

**Provenance log:**
```text
asset: icon_v1.png
tool: <nama/versi>
prompt: <ringkas>
date: YYYY-MM-DD
reviewer: <nama>
license: commercial use per tool terms
notes: no living-artist style, no trademark
```

---

## 7. Privasi & Perlindungan Data

**Indonesia — UU PDP No. 27/2022:**
- Consent eksplisit untuk data tertentu.
- Tujuan terbatas dan transparan.
- Minimisasi data.
- Keamanan data.
- Hak subjek data: akses, koreksi, hapus, tarik consent.
- Notifikasi kebocoran sesuai ketentuan.
- Transfer internasional dengan perlindungan yang memadai.

**GDPR/UK GDPR (jika ada pengguna EU/UK):**
- Legal basis (consent untuk personalized ads).
- Privacy notice.
- Data subject rights.
- DPA dengan vendor.
- Consent Management Platform.

**COPPA (jika ada pengguna anak US):**
- No collection of personal data from under 13 without parental consent.
- No behavioral ads.
- Parental gate untuk pembelian.

**CCPA/CPRA (California):**
- Notice at collection.
- Right to opt out of sale/share (jika berlaku).
- Deletion request.

**Praktik minimum:**
- Privacy policy dapat diakses sebelum consent.
- Data safety form cocok dengan SDK.
- Tidak ada PII di analytics.
- Ad ID hanya dengan consent.
- Deletion request berfungsi.

---

## 8. Ketentuan Layanan (Outline)

1. Penerimaan ketentuan.
2. Lisensi terbatas untuk menggunakan game.
3. Akun (jika ada) dan keamanan.
4. Pembelian virtual: non-refundable kecuali diwajibkan hukum/toko; tidak ada nilai uang.
5. Perilaku terlarang: cheat, reverse engineering, eksploitasi, konten ilegal.
6. Konten pengguna (jika ada): lisensi, moderasi.
7. Hak kekayaan intelektual.
8. Penafian dan batasan tanggung jawab.
9. Penghentian layanan.
10. Perubahan ketentuan.
11. Hukum yang berlaku dan penyelesaian sengketa.
12. Kontak.

**Catatan:** ketentuan tidak boleh menghilangkan hak konsumen yang diwajibkan hukum.

---

## 9. Kepatuhan Toko

**Google Play:**
- Developer Distribution Agreement.
- IP policy (jangan meniru/menyalahgunakan merek).
- Impersonation policy.
- Metadata policy (no misleading claims, no competitor spam).
- Ads policy.
- Families policy.
- Payments policy.
- User Data policy.
- Data safety.

**Apple App Store (nanti):**
- App Review Guidelines (4.1 copycat, 3.1 payments, 5.1 privacy).
- ATT untuk tracking.
- Privacy nutrition label.

**Leaderboard & UGC:**
- Display name adalah **user-generated content** — wajib ada moderasi, filter, report, dan ban.
- Jangan menampilkan foto, email, atau kontak publik.
- Jangan mengklaim leaderboard "100% bebas konten tidak pantas"; jelaskan bahwa moderasi dilakukan setelah report.
- Kebijakan toko dapat meminta bukti mekanisme report dan respons.
- Pacer/bot wajib berlabel; menyembunyikan label dapat dianggap misrepresentation.
- Jika pemain bisa memilih nama, sediakan ToS dan kebijakan konten.

---

## 10. Takedown & Sengketa

Jika menerima keluhan:
1. Jangan panik dan jangan menghapus bukti.
2. Catat tanggal, pengirim, dan isi keluhan.
3. Verifikasi klaim (merek, aset, kode).
4. Hentikan distribusi aset yang disengketakan sementara.
5. Hubungi counsel.
6. Tanggapi sesuai prosedur toko/DMCA.
7. Dokumentasikan resolusi.

Jika kita merasa ditiru:
1. Kumpulkan bukti (screenshot, tanggal, kemiripan).
2. Konsultasi counsel.
3. Ajukan complaint melalui jalur resmi.
4. Jangan melakukan serangan publik tanpa bukti.

---

## 11. Pajak & Bisnis (Ringkas)

- PPN atas barang/jasa digital dapat berlaku; cek kewajiban sebagai penjual.
- Pajak penghasilan atas revenue IAP/ads.
- Pembayaran dari Google/AdMob dapat memiliki withholding tax; isi formulir pajak yang benar.
- Pisahkan rekening bisnis dan pribadi.
- Konsultasi akuntan/konsultan pajak.

---

## 12. Checklist Legal Sebelum Launch

- [x] Keputusan nama final disetujui: **KuboSnap** (`com.kubosnap.app`, `D-014` / `D-016`, 0 tabrakan di Google Play).
- [ ] Pencarian & pendaftaran merek formal **KuboSnap** (DJKI/USPTO/EUIPO, kelas Nice 9 & 41) selesai sebelum rilis publik.
- [x] Nama paket unik (`com.kubosnap.app`).
- [x] Semua aset punya lisensi/provenance (§14 di bawah).
- [x] Aset AI studio brand direview dan didokumentasikan (§6 & §14).
- [x] Font/musik/SFX berlisensi komersial / 100% Own IP.
- [x] Tidak ada merek pesaing di metadata.
- [ ] Privacy policy sesuai UU PDP/GDPR/COPPA di-host di URL HTTPS publik (draf siap: [`privacy-policy.md`](privacy-policy.md)).
- [ ] Terms of service di-host di URL HTTPS publik (draf siap: [`terms-of-service.md`](terms-of-service.md)).
- [x] Data safety cocok dengan SDK ([`14-store-readiness.md`](14-store-readiness.md) §4).
- [x] Content rating terisi ([`14-store-readiness.md`](14-store-readiness.md) §3).
- [x] IAP/refund policy jelas.
- [ ] Takedown contact aktif (`support@kubosnap.app` / `privacy@kubosnap.app`).
- [ ] Counsel review untuk risiko tinggi.
- [x] Kebijakan display name & moderasi tersedia.
- [x] Mekanisme report/block dan SLA respons.
- [x] Pacer berlabel di semua permukaan (app, screenshot, video).
- [x] Leaderboard opt-out dan deletion request berfungsi.
- [x] ToS mencakup UGC (display name) dan perilaku terlarang.

---

## 13. Keputusan yang Dibutuhkan

1. ~~Apakah working title awal dipertahankan atau diganti?~~ **APPROVED (`D-014` / `D-016`):** Diganti penuh ke **KuboSnap** (`com.kubosnap.app`).
2. Siapa yang melakukan trademark search & pendaftaran formal **KuboSnap** (DJKI/USPTO/EUIPO) dan kapan?
3. Apakah perlu mendaftarkan merek **KuboSnap** di DJKI sejak soft launch?
4. Apakah perlu DPA dengan vendor analytics/ads?
5. Apakah target pasar mencakup EU/UK/US (menentukan GDPR/COPPA)?
6. Apakah game akan masuk Families program?
7. Siapa counsel/advisor yang menangani sengketa?
8. Apakah display name boleh dikustomisasi bebas, atau hanya preset + nomor?
9. Berapa lama data leaderboard disimpan dan bagaimana proses hapusnya? *(Tercatat di [`privacy-policy.md`](privacy-policy.md) §6: League 12 bln, Daily 90 hari, Report 12 bln, Analytics 14 bln.)*
10. Apakah perlu DPA dengan Firebase/AdMob untuk pengguna EU?

---

## 14. Log Provenance Aset & Audit Lisensi Paket (MVP)

**Keputusan Merek & Paket Final (`D-014` / `D-016` — APPROVED: KuboSnap):**  
Untuk menghilangkan risiko konflik merek dari working title awal (lihat Bagian 1–2 di atas), rilis MVP menggunakan identitas merek resmi **`KuboSnap`** dengan package ID unik **`com.kubosnap.app`** dan salt Daily Challenge **`"kubosnap-v1:"`**. Seluruh metadata toko, privasi, ketentuan layanan, studio brand asset suite, dan audio diproduksi secara orisinal untuk `KuboSnap` (lihat [`14-store-readiness.md`](14-store-readiness.md), [`privacy-policy.md`](privacy-policy.md), dan [`terms-of-service.md`](terms-of-service.md)).

### 14.1 Log Provenance Aset Orisinal (100% Original IP)

Seluruh aset audio dibuat secara prosedural murni menggunakan Python internal tanpa sampel pihak ketiga. Seluruh **KuboSnap Studio Brand Asset Suite** dihasilkan secara orisinal melalui **Antigravity `generate_image`** (mematuhi penuh Bagian 6: tanpa meniru gaya artis hidup, tanpa karakter/merek pihak ketiga, lulus review manusia/audit) dan dipaketkan secara deterministik lintas dimensi/platform oleh skrip internal `tools/generate_brand_assets.py`.

| Aset / Kelompok Aset | File / Path Aset | Metode & Skrip Sumber | Lisensi & Kepemilikan | Tanggal Audit | Catatan Kepatuhan |
|---|---|---|---|---|---|
| **Audio SFX & Musik Prosedural** | `app/assets/audio/*.wav` (13 SFX + `bgm_base.wav`, `bgm_combo.wav`) | Sintesis gelombang prosedural murni (`tools/generate_audio.py`, Python stdlib `math`/`wave`/`struct`) — envelope ADSR, harmonik, dan perkusi sintetis orisinal. | **100% Own IP** (karya orisinal internal; bebas klaim royalti pihak ketiga) | 2026-12-05 | Zero sampel eksternal; zero audio AI; siap penggunaan komersial lintas platform. |
| **KuboSnap Studio Brand Kit — Store & Press Assets** | `docs/assets/kubosnap_icon_1024.png`, `docs/assets/kubosnap_icon_512.png`, `docs/assets/kubosnap_logo_dark.png`, `docs/assets/kubosnap_logo_light.png`, `docs/assets/kubosnap_mark_transparent.png`, `docs/assets/kubosnap_feature_1024x500.png`, `docs/assets/kubosnap_feature_id_1024x500.png`, `docs/assets/kubosnap_brand_sheet.png`, `docs/assets/masters/*` | Dihasilkan secara orisinal via **Antigravity `generate_image`** + dipaketkan/di-compose secara deterministik oleh `tools/generate_brand_assets.py` (kubus geometris faceted orisinal KuboSnap di latar `#0D1526` / terang). | **100% Original IP** (commercial use cleared per tool terms; milik proyek KuboSnap) | 2026-12-05 | Mematuhi §6 AI Asset Policy: zero gaya artis hidup, zero merek/ikon kompetitor, zero klaim `"No Ads"` pada feature graphic, lulus review visual. |
| **In-App Brand UI Marks** | `app/assets/images/kubosnap_logo_mark.png`, `app/assets/images/kubosnap_logo_horizontal.png` | Turunan deterministik dari master KuboSnap via `tools/generate_brand_assets.py`. | **100% Original IP** | 2026-12-05 | Dipakai pada Splash, Home, dan brand surfaces; teruji kontras tinggi. |
| **Android Adaptive Icons & Native Dark Splash** | `app/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`, `mipmap-*/ic_launcher_foreground.png`, `mipmap-*/ic_launcher.png`, `drawable*/launch_background.xml` & splash mark (`#0D1526`) | Turunan deterministik dari master KuboSnap via `tools/generate_brand_assets.py` dengan safe-zone adaptive icon Android (`108dp` canvas / `66dp` safe zone) & latar gelap `#0D1526`. | **100% Original IP** | 2026-12-05 | Zero kemiripan dengan ikon kompetitor; terbaca jelas pada `48×48` di latar terang/gelap. |
| **Web PWA Icons & Favicon** | `app/web/icons/Icon-192.png`, `Icon-512.png`, `Icon-maskable-192.png`, `Icon-maskable-512.png`, `app/web/favicon.png` | Turunan deterministik dari master KuboSnap via `tools/generate_brand_assets.py`. | **100% Original IP** | 2026-12-05 | Selaras dengan `app/web/manifest.json` (`KuboSnap`, `#0D1526`). |
| **Tipografi UI** | Sistem Android (`Roboto`) & Flutter Material default | Font bawaan OS / Flutter SDK. | Lisensi OS / Apache-2.0 (`Roboto`) | 2026-12-05 | Tidak meredistribusikan file font pihak ketiga tanpa lisensi. |

### 14.2 Audit Lisensi Paket Flutter / Dart (`app/pubspec.yaml` & `app/pubspec.lock`)

Seluruh dependensi langsung dan versi terkunci (`app/pubspec.lock`) telah diaudit lisensinya:

| Paket | Versi Terkunci (`pubspec.lock`) | Scope | Lisensi | Kompatibel Komersial |
|---|---|---|---|---|
| `flame` | `1.38.2` | Runtime | **MIT** | Ya |
| `crypto` | `3.0.8` | Runtime | **BSD-3-Clause** | Ya |
| `path_provider` | `2.1.6` | Runtime | **BSD-3-Clause** | Ya |
| `intl` | `0.20.3` | Runtime | **BSD-3-Clause** | Ya |
| `flutter_localizations` | Flutter SDK (`3.50.0`) | Runtime | **BSD-3-Clause** | Ya |
| `audioplayers` | `6.8.1` | Runtime | **MIT** | Ya |
| `google_mobile_ads` | `9.2.0` | Runtime (`!kIsWeb`) | **Apache-2.0** | Ya |
| `in_app_purchase` | `3.3.1` | Runtime (`!kIsWeb`) | **BSD-3-Clause** | Ya |
| `firebase_core` | `5.2.0` | Runtime | **BSD-3-Clause** | Ya |
| `firebase_auth` | `7.1.0` | Runtime | **BSD-3-Clause** | Ya |
| `cloud_firestore` | `7.2.0` | Runtime | **BSD-3-Clause** | Ya |
| `cloud_functions` | `7.1.0` | Runtime | **BSD-3-Clause** | Ya |
| `firebase_analytics` | `13.1.0` | Runtime | **BSD-3-Clause** | Ya |
| `firebase_remote_config` | `7.1.0` | Runtime | **BSD-3-Clause** | Ya |
| `firebase_app_check` | `0.5.2` | Runtime | **BSD-3-Clause** | Ya |
| `material_ui` | `1.12.0` | Runtime | **BSD-3-Clause** | Ya |
| `cupertino_icons` | `1.0.9` | Runtime | **MIT** | Ya |
| `flutter_lints` | `6.0.0` | Dev only | **BSD-3-Clause** | Ya |

### 14.3 Audit Lisensi Paket Backend Cloud Functions (`backend/functions/package.json`)

| Paket | Versi (`package.json`) | Scope | Lisensi | Kompatibel Komersial |
|---|---|---|---|---|
| `firebase-functions` | `^7.4.0` (`7.4.0`) | Runtime (Server) | **MIT** | Ya |
| `firebase-admin` | `^14.5.1` (`14.5.1`) | Runtime (Server) | **Apache-2.0** | Ya |
| `typescript` | `^5.8.3` | Dev / Build only | **Apache-2.0** | Ya |
| `vitest` | `^3.1.4` | Dev / Test only | **MIT** | Ya |
| `@firebase/rules-unit-testing` | `^6.0.0` | Dev / Test only | **Apache-2.0** | Ya |
| `@types/node` | `^22.15.0` | Dev / Types only | **MIT** | Ya |

### 14.4 Kesimpulan Audit Copyleft (Zero GPL / AGPL)

- **Hasil Pemindaian:** **0 dependensi berlisensi GPL, LGPL, atau AGPL** pada seluruh paket Flutter/Dart (diverifikasi terhadap `app/pubspec.lock` dan file `LICENSE` di pub cache lokal) serta paket backend Node.js/TypeScript (`backend/functions/package.json`).
- **Tipe Lisensi Aktif:** 100% permisif (**MIT**, **BSD-3-Clause**, dan **Apache-2.0**), sepenuhnya kompatibel untuk distribusi komersial di Google Play dan Web.
- **Kewajiban Atribusi:** Pemberitahuan hak cipta dan teks lisensi open-source dipertahankan di dalam aplikasi melalui halaman lisensi standar Flutter (`showLicensePage` / `LicenseRegistry` pada menu **Settings → Open Source Licenses**).

