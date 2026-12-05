# Blockcrush — Brand, Naming & Legal

Versi: 0.1  
Dokumen ini bukan nasihat hukum. Gunakan sebagai checklist untuk dibawa ke counsel.

Dokumen terkait: [`05-safety-guardrails.md`](05-safety-guardrails.md), [`08-store-listing-and-aso.md`](08-store-listing-and-aso.md)

---

## 1. Ringkasan Risiko

| Risiko | Tingkat | Catatan |
|---|---|---|
| Nama "Blockcrush" mirip "Block Crush: Block Puzzle" | Tinggi | Sudah ada di Google Play (Wonderful Studio) |
| Nama "Block Blast!" milik Hungry Studio | Tinggi | Jangan dipakai di metadata, kode, atau marketing |
| UI/art terlalu mirip game lain | Sedang | Mekanik boleh, ekspresi tidak |
| Aset AI tanpa lisensi jelas | Sedang | Perlu provenance dan review |
| Klaim "no ads" menyesatkan | Sedang | Rewarded ads tetap ada |
| Data safety tidak cocok dengan SDK | Sedang | Penyebab umum penolakan |
| Musik/font tanpa lisensi komersial | Sedang | Simpan bukti lisensi |

---

## 2. Analisis Nama

### 2.1 Fakta

- "Block Blast!" adalah game puzzle blok populer dari Hungry Studio.
- "Block Crush: Block Puzzle" adalah game lain dari Wonderful Studio yang sudah ada di Google Play.
- "Blockcrush" (satu kata) secara fonetik sangat dekat dengan "Block Crush" (dua kata).
- Merek terdaftar atau tidak, risiko kebingungan konsumen tetap ada.

### 2.2 Implikasi

- Google Play dapat menolak metadata jika dianggap menyesatkan atau melanggar hak merek.
- Pemilik merek dapat mengajukan complain/takedown.
- ASO akan sulit karena pengguna mencari "Block Blast", bukan "Blockcrush".
- Rebrand setelah launch mahal: logo, screenshot, domain, sosial, ulasan, dan ingatan pemain.

### 2.3 Opsi

| Opsi | Kelebihan | Kekurangan | Rekomendasi |
|---|---|---|---|
| Pertahankan "Blockcrush" | Nama sudah dipakai di brief; mudah diingat | Risiko konflik tinggi | Hanya jika search clear + logo distintif |
| "Blokcrush" (ejaan ID) | Sedikit lebih unik; relevan pasar ID | Masih dekat secara fonetik | Cek merek; opsi kedua |
| "Kubik Crush" | Jauh dari konflik; mudah diucapkan | Perlu brand building | Opsi aman |
| "Blockcrush: [subjudul distintif]" | Mempertahankan nama + diferensiasi | Tidak menghilangkan risiko utama | Sementara, sambil cek legal |
| Ganti total | Risiko rendah | Kehilangan identitas awal | Jika search menemukan konflik |

### 2.4 Rencana Pencarian Merek

1. **DJKI** (Direktorat Jenderal Kekayaan Intelektual) — kelas Nice 9 (perangkat lunak/game) dan 41 (hiburan).
2. **USPTO TESS** — kelas 9/41.
3. **EUIPO eSearch** — kelas 9/41.
4. **WIPO Global Brand Database**.
5. **Google Play / App Store** — cek nama dan ikon.
6. **Domain** — `.com`, `.id`, `.game`; handle sosial.
7. **Common law** — cari penggunaan sebelumnya di komunitas/game.

**Keputusan:** jika ada merek terdaftar yang identik/mirip di kelas 9/41, jangan pakai nama tersebut tanpa pendapat counsel.

### 2.5 Nama Paket

- Gunakan `com.<studio>.blockcrush` atau `com.<studio>.blokcrush`.
- Jangan memakai `com.block.*`, `com.blockblast.*`, atau pola yang menyerupai game lain.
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

- [ ] Trademark search "Blockcrush"/"Blokcrush" selesai.
- [ ] Keputusan nama final dan cadangan.
- [ ] Nama paket unik.
- [ ] Semua aset punya lisensi/provenance.
- [ ] Aset AI direview dan didokumentasikan.
- [ ] Font/musik/SFX berlisensi komersial.
- [ ] Tidak ada merek pesaing di metadata.
- [ ] Privacy policy sesuai UU PDP/GDPR/COPPA.
- [ ] Terms of service tersedia.
- [ ] Data safety cocok dengan SDK.
- [ ] Content rating terisi.
- [ ] IAP/refund policy jelas.
- [ ] Takedown contact tersedia.
- [ ] Counsel review untuk risiko tinggi.
- [ ] Kebijakan display name & moderasi tersedia.
- [ ] Mekanisme report/block dan SLA respons.
- [ ] Pacer berlabel di semua permukaan (app, screenshot, video).
- [ ] Leaderboard opt-out dan deletion request berfungsi.
- [ ] ToS mencakup UGC (display name) dan perilaku terlarang.

---

## 13. Keputusan yang Dibutuhkan

1. Apakah "Blockcrush" dipertahankan atau diganti?
2. Siapa yang melakukan trademark search dan kapan?
3. Apakah perlu mendaftarkan merek di DJKI?
4. Apakah perlu DPA dengan vendor analytics/ads?
5. Apakah target pasar mencakup EU/UK/US (menentukan GDPR/COPPA)?
6. Apakah game akan masuk Families program?
7. Siapa counsel/advisor yang menangani sengketa?
8. Apakah display name boleh dikustomisasi bebas, atau hanya preset + nomor?
9. Berapa lama data leaderboard disimpan dan bagaimana proses hapusnya?
10. Apakah perlu DPA dengan Firebase/AdMob untuk pengguna EU?
