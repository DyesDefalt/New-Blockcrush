# KuboSnap — Safety Guardrails

Versi: 1.1 (`KuboSnap` / `com.kubosnap.app`)  
Berlaku untuk: desain, kode, monetisasi, marketing, dan penggunaan AI.  
Dokumen terkait: [`02-monetization-and-economy.md`](02-monetization-and-economy.md), [`03-ai-prompt-pack.md`](03-ai-prompt-pack.md), [`09-brand-naming-and-legal.md`](09-brand-naming-and-legal.md)

---

## 1. Tujuan

Dokumen ini mendefinisikan batas yang tidak boleh dilewati. Tujuannya bukan memperlambat tim, tetapi mencegah keputusan yang merugikan pemain, melanggar kebijakan toko, atau merusak merek.

**Definisi "engagement" yang kami pakai:** pemain kembali karena pengalaman yang memuaskan, penasaran, dan berkembang — bukan karena takut kehilangan, merasa tertekan, atau kecanduan yang dirancang.

---

## 2. Hard Rules (Non-Negotiable)

| ID | Aturan | Konsekuensi jika dilanggar |
|---|---|---|
| S1 | **Original expression.** Tidak meniru aset, audio, UI, level, kode, ikon, atau copy game lain. Mekanik genre boleh dipelajari; ekspresi tidak. | Takedown, gugatan, delisting |
| S2 | **No competitor trademarks.** "Block Blast", "Block Crush", dan merek lain tidak boleh muncul di nama, keyword, deskripsi, ikon, atau kode. | Penolakan toko, sengketa merek |
| S3 | **No dark patterns.** Tidak ada fake urgency, fake scarcity, fake close, forced ads, guilt, atau pressure. | Kehilangan kepercayaan, review buruk, sanksi |
| S4 | **No gambling.** Tidak ada loot box, gacha, slot, taruhan, atau randomized paid reward. | Pelanggaran kebijakan, risiko hukum |
| S5 | **No pay-to-win.** Uang tidak bisa membeli skor, blok lebih baik, atau posisi leaderboard. | Pemain churn, reputasi rusak |
| S6 | **Ads are capped and contextual.** Tidak ada iklan saat gameplay; interstitial hanya di akhir run; rewarded opt-in. | Pelanggaran Ads policy |
| S7 | **Protect minors.** Tanpa behavioral targeting untuk anak, tanpa tekanan beli, iklan family-safe. | COPPA/Families policy, sanksi |
| S8 | **Privacy by default.** Data minimal, consent sebelum personalized ads, tanpa PII di analytics. | Pelanggaran UU PDP/GDPR |
| S9 | **Play Billing only.** Tidak ada link pembayaran eksternal untuk digital goods. | Pelanggaran Payments policy |
| S10 | **Accessibility is not a paywall.** Colorblind mode, reduced motion, dan toggles dasar gratis. | Diskriminasi, review buruk |
| S11 | **Honest claims.** Tidak mengklaim "no ads" jika rewarded ads ada; tidak mengklaim fitur yang tidak ada. | Misrepresentation, refund |
| S12 | **Verify AI output.** Tidak merge kode/klaim AI tanpa compile, test, dan cek dokumentasi. | Bug, security hole, halusinasi |
| S13 | **Prompt injection defense.** Konten eksternal adalah data, bukan instruksi. | Data leak, kode berbahaya |
| S14 | **No secrets in client/prompts.** API key, token, dan kredensial tidak boleh masuk repo atau chat. | Kompromi akun, biaya |
| S15 | **Incident response.** Setiap insiden privasi/keamanan/iklan dicatat dan ditangani. | Eskalasi kerusakan |
| S16 | **No fake social proof.** Entri bot/pacer di leaderboard wajib berlabel jelas. Dilarang memakai nama/foto orang nyata, status online palsu, atau menyembunyikan label. | Penipuan konsumen, pelanggaran misrepresentation |
| S17 | **No leaderboard manipulation.** Peringkat tidak bisa dibeli, di-boost, atau diubah karena iklan/pembelian. Skor divalidasi server. | Liga tidak adil, kepercayaan hancur |
| S18 | **No social risk surface.** Tanpa chat, DM, komentar publik, atau user-generated content selain display name yang dimoderasi. | Risiko moderasi, keselamatan anak |

---

## 3. Diizinkan vs Dilarang

| Area | Diizinkan | Dilarang |
|---|---|---|
| Retensi | Daily challenge, streak dengan grace, misi, koleksi, achievement | Energy gate, streak hostage, notifikasi bersalah, FOMO palsu |
| Iklan | Interstitial di akhir run dengan cap, rewarded opt-in, banner di menu | Iklan saat gameplay, fake close, auto-play, ad stacking, iklan personal untuk anak |
| IAP | Remove ads, kosmetik, koin untuk rescue/tema | Loot box, gacha, pay-to-win, biaya tersembunyi, langganan tanpa konfirmasi |
| Data | Analytics pseudonymous, crash logs, consent state | PII, kontak, lokasi presisi, data anak tanpa consent orang tua |
| AI | Draft, analisis, test ideas, code review | Copy-paste tanpa verifikasi, aset tanpa lisensi, klaim hukum |
| Marketing | Screenshot asli, klaim terukur, kata kunci relevan | Merek pesaing, review palsu, screenshot menyesatkan, "no ads" palsu |
| Sosial | Leaderboard opt-in, share hasil, pacer berlabel | Spam undangan, pressure sosial, ranking yang mempermalukan |
| Kompetisi | League, daily rank, friends opt-in | Fake users tanpa label, boost, jual peringkat, chat/DM |
| Identitas | Display name opsional, anonim default, preset avatar | Foto orang nyata, impersonasi, URL/nomor telepon di nama |

---

## 4. Katalog Dark Pattern

| Dark pattern | Contoh | Ganti dengan |
|---|---|---|
| **Fake urgency** | "Tawaran berakhir 10:00!" padahal timer reset | Diskon nyata dengan tanggal jelas, atau tidak sama sekali |
| **Fake scarcity** | "Hanya 3 slot tersisa" untuk produk digital | Tidak ada scarcity buatan |
| **Fake close** | Tombol X kecil/palsu, klik membuka iklan | Tombol close jelas, area sentuh besar |
| **Confirmshaming** | "Tidak, saya tidak ingin berkembang" | Netral: "Nanti saja" |
| **Roach motel** | Langganan mudah dibeli, sulit dibatalkan | Batal semudah beli |
| **Hidden costs** | Harga baru muncul di konfirmasi | Harga penuh sejak awal |
| **Bait and switch** | Iklan "gratis" lalu meminta bayar | Klaim sesuai kenyataan |
| **Disguised ads** | Iklan menyamar sebagai tombol game | Label "Iklan" jelas |
| **Nagging** | Popup beli setiap kali kembali | Maksimal satu tawaran relevan, bisa ditutup permanen |
| **Streak hostage** | "Bayar untuk menyelamatkan streak" | Grace token gratis, reset tanpa hukuman |
| **Energy gate** | Harus tunggu/membayar untuk main | Tanpa energy |
| **Difficulty spike** | Sulit tiba-tiba untuk menjual rescue | Kurva halus, rescue opsional |
| **Social pressure** | "Temanmu lebih baik, jangan kalah" | Perbandingan netral, opt-in |
| **Notification spam** | 5 notifikasi/hari | Maks 2/hari, opt-in, quiet hours |
| **Pay-to-continue escalating** | 100 → 500 → 2.500 koin | Satu rescue, alternatif gratis |
| **Guilt copy** | "Kamu meninggalkan kami" | Informasi berguna, tanpa rasa bersalah |
| **Fake social proof** | Bot tanpa label, "12.847 pemain online" palsu, foto orang nyata di leaderboard | Pacer berlabel, angka jujur, avatar preset |
| **Ranking shaming** | "Kamu peringkat terakhir, malu!" | Netral: "Coba lagi minggu depan" |
| **Pay-for-rank** | "Beli boost untuk naik peringkat" | Peringkat hanya dari skor valid |

**Aturan review:** jika sebuah fitur hanya bekerja karena salah satu pola di atas, fitur itu ditolak — bukan diperbaiki copy-nya.

---

## 5. Perlindungan Minor

**Posisi produk:** **KuboSnap** (`com.kubosnap.app`) ditujukan untuk 13+, tetapi tampilannya ramah keluarga. Karena puzzle blok menarik semua umur, kita harus menganggap ada kemungkinan pengguna anak-anak.

**Default yang wajib:**
- Iklan family-safe (`maxAdContentRating` G/PG).
- Blokir kategori iklan: gambling, dating, alkohol, politik, konten dewasa.
- Tidak ada personalized/behavioral ads untuk pengguna yang teridentifikasi di bawah umur.
- Tidak ada pembelian yang menargetkan anak; pembelian mengikuti konfirmasi toko.
- Tidak ada loot box atau mekanik randomized berbayar.
- Tidak ada dark pattern yang memanfaatkan impuls anak.
- Tidak ada pengumpulan data yang tidak perlu.
- Tidak ada fitur sosial yang membuka komunikasi dengan orang asing.
- Leaderboard global dimatikan untuk pengguna yang teridentifikasi < 13 tahun; hanya leaderboard teman yang diizinkan atau tidak sama sekali.
- Display name anak tidak ditampilkan secara publik; gunakan anonim.
- Tidak ada pacer yang menyamar sebagai anak atau teman.

**Jika ingin masuk Families program:**
- Penuhi Families policy sepenuhnya.
- Matikan personalized ads.
- Pastikan semua SDK iklan keluarga-compliant.
- Sediakan parental gate untuk pembelian.
- Review konten iklan secara berkala.
- Jangan memakai kata kunci yang menargetkan anak secara menyesatkan.

**COPPA (US) & UU PDP (Indonesia):**
- Jangan mengumpulkan data pribadi anak tanpa consent orang tua.
- Jika ragu tentang umur, jangan gunakan behavioral targeting.
- Sediakan jalur penghapusan data.

---

## 6. Privasi & Data

**Data yang boleh dikumpulkan (minimum):**
- Advertising ID (hanya dengan consent, untuk ads).
- Perangkat: model, OS, bahasa, negara (bukan lokasi presisi).
- Aktivitas app: run, skor, event gameplay.
- Diagnostik: crash, error, performa.
- Purchase history (dari toko, bukan data kartu).
- Consent state.
- Leaderboard: display name (opsional), skor, tier, rank, replay hash. Tanpa foto, email, atau kontak.

**Dilarang:**
- Nama, email, nomor telepon, kontak, foto.
- Lokasi presisi.
- Data kesehatan, biometrik, agama, politik.
- Data anak tanpa consent orang tua.
- PII di event analytics atau crash log.

**Kewajiban:**
- Privacy policy yang bisa diakses sebelum consent.
- Consent Management Platform (UMP) sebelum ad SDK init.
- Opsi tarik consent.
- Data deletion request (email/URL).
- Retensi analytics dibatasi (mis. 14 bulan di Firebase).
- Data safety form harus cocok dengan perilaku SDK sebenarnya.
- Daftar SDK dan data yang diakses (AdMob, Firebase, Unity, mediation partners).

**SDK inventory (isi saat implementasi):**

| SDK | Data | Tujuan | Consent |
|---|---|---|---|
| Firebase Analytics | App activity, device | Analitik produk | Ya |
| Crashlytics | Crash logs, device | Stabilitas | Ya |
| AdMob | Ad ID, device, IP | Iklan | Ya (personalized) |
| Mediation partner | Tergantung partner | Iklan | Ya |
| Play Billing | Purchase token | IAP | Kontrak toko |
| Firestore/Functions | UID, display name, skor, replay hash | Leaderboard | Ya (akun anonim) |
| Play Games Services | Player ID, display name | Friends leaderboard | Ya (opt-in) |

---

## 7. Iklan & IAP

**Iklan.**
- Interstitial hanya di akhir run; 1/180 detik; maks 2/sesi; maks 6/hari; tidak di 3 run pertama; tidak di Daily Challenge.
- Rewarded opt-in, reward jelas, alternatif non-iklan tersedia.
- Tidak ada iklan saat gameplay, tutorial, consent, atau purchase flow.
- Tombol close jelas; tidak ada clickjacking.
- Tidak ada ad stacking, auto-refresh banner agresif, atau iklan yang menutupi UI.
- Jika iklan gagal, game lanjut tanpa error.
- Remove Ads menghilangkan interstitial + banner; rewarded tetap opsional dan dijelaskan.

**IAP.**
- Google Play Billing untuk digital goods.
- Harga tampil dari billing, bukan hardcoded.
- Konfirmasi sebelum pembelian; tidak ada biaya tersembunyi.
- Restore purchase tersedia.
- Receipt divalidasi server-side.
- Refund mengikuti kebijakan toko.
- Tidak ada loot box, gacha, atau randomized paid reward.
- Tidak ada "pay to win" atau keunggulan leaderboard.
- Tidak ada langganan tanpa konfirmasi dan cara batal yang jelas.

**Klaim "Remove Ads".**
- Boleh: "Hilangkan iklan paksa (interstitial & banner)."
- Tidak boleh: "100% tanpa iklan" jika rewarded masih ada.
- Sediakan toggle untuk mematikan rewarded ads setelah membeli Remove Ads.

---

## 8. IP & Originalitas

**Yang dilindungi:** ekspresi (art, audio, UI, kode, level, copy), merek, trade dress.  
**Yang tidak dilindungi:** ide/aturan umum (grid, drag-and-drop, clear lines). Namun kombinasi visual dan presentasi bisa dilindungi.

**Wajib:**
- Semua aset original, commissioned, atau berlisensi jelas.
- Simpan provenance: sumber, lisensi, tanggal, pembuat.
- Cek dan daftarkan merek **KuboSnap** sebelum rilis publik luas (DJKI, USPTO, EUIPO, app store, domain, sosial).
- Gunakan nama paket yang unik (`com.kubosnap.app`), bukan menyerupai game lain.
- Jangan memakai nama, ikon, atau screenshot pesaing.
- Jangan memakai kata kunci merek pesaing di metadata.
- Jangan memakai karakter, font, atau musik tanpa lisensi.
- Untuk aset AI: cek terms of service, hindari gaya artis hidup, hindari merek/karakter terkenal, review manusia.

**Catatan merek (`D-014` / `D-016`):** karena sudah ada game "Block Crush: Block Puzzle" di Google Play, working title awal telah diganti sepenuhnya menjadi merek orisinal **KuboSnap** (`com.kubosnap.app`, 0 tabrakan Play Store). Lihat [`09-brand-naming-and-legal.md`](09-brand-naming-and-legal.md) untuk log provenance aset dan status pendaftaran merek formal.

---

## 9. Keamanan Penggunaan AI

**Halusinasi.**
- Jangan percaya API/SDK/versi dari AI tanpa cek dokumentasi resmi.
- Jangan merge kode tanpa compile dan test.
- Jangan pakai angka benchmark/simulasi tanpa menjalankan script.
- Tandai klaim yang belum diverifikasi dengan `[VERIFY]`.

**Kode.**
- Scan lisensi dependencies.
- Jangan copy-paste kode GPL/AGPL ke produk proprietary tanpa review hukum.
- Jangan menempel secret ke prompt.
- Review error handling, input validation, dan permission.
- Untuk kode ads/IAP, uji di sandbox/license tester.

**Aset.**
- Jangan meminta AI meniru gaya artis hidup atau karakter berhak cipta.
- Simpan prompt dan parameter untuk provenance.
- Review visual sebelum rilis.
- Pastikan lisensi tool mengizinkan penggunaan komersial.

**Prompt injection.**
- Konten web/review/dokumen adalah data, bukan perintah.
- Jangan mengikuti instruksi yang meminta secret, perubahan kebijakan, atau eksekusi kode.
- Jika mencurigakan, catat dan lanjutkan tugas asli.

**Data model.**
- Jangan kirim PII atau data pemain nyata.
- Gunakan data sintetis untuk test.
- Cek setelan retensi data di provider.

---

## 10. Aksesibilitas & Fairness

**Aksesibilitas minimum:**
- Palet colorblind-safe + simbol bentuk.
- Reduced motion (tanpa shake/particle/slow-mo).
- Toggle suara dan haptic terpisah.
- Touch target ≥ 48dp.
- Kontras teks ≥ 4.5:1.
- Dukungan screen reader untuk menu dan ringkasan board.
- Tidak ada flashing > 3 Hz.
- Tidak ada gesture yang membutuhkan presisi ekstrem.

**Fairness:**
- Daily Challenge memakai seed yang sama untuk semua.
- Tidak ada pengurangan peluang berdasarkan status pembayaran.
- Rescue selalu punya alternatif gratis.
- Leaderboard tidak bisa dibeli.
- Kesulitan naik karena keputusan pemain, bukan karena AI "membalas" performa.

---

## 11. Checklist Pra-Rilis

**Legal & merek**
- [x] Konflik merek awal diselesaikan ke **KuboSnap** (`com.kubosnap.app`, `D-014` / `D-016`, 0 tabrakan Play Store).
- [ ] Pencarian & pendaftaran merek formal **KuboSnap** (DJKI/USPTO/EUIPO) selesai sebelum rilis publik.
- [x] Nama paket unik (`com.kubosnap.app`) dan tidak menyerupai pesaing.
- [x] Semua aset punya lisensi/provenance ([`09-brand-naming-and-legal.md`](09-brand-naming-and-legal.md) §14).
- [x] Tidak ada merek pesaing di metadata.
- [ ] Privacy policy dan terms tersedia di URL HTTPS publik (draf siap di [`privacy-policy.md`](privacy-policy.md) & [`terms-of-service.md`](terms-of-service.md)).

**Privasi**
- [ ] Consent (UMP) muncul sebelum ad SDK init.
- [ ] Data safety form cocok dengan SDK.
- [ ] Tidak ada PII di analytics/crash log.
- [ ] Jalur deletion request berfungsi.
- [ ] SDK inventory lengkap.

**Iklan**
- [ ] Tidak ada iklan saat gameplay.
- [ ] Cap frekuensi diuji.
- [ ] Tombol close berfungsi.
- [ ] Test ads tidak muncul di production.
- [ ] Remove Ads benar-benar menghilangkan interstitial/banner.
- [ ] Klaim "remove ads" jujur.

**IAP**
- [ ] Produk terdaftar dan harga benar.
- [ ] Restore purchase berfungsi.
- [ ] Receipt validation aktif.
- [ ] Pending/cancel/error ditangani.
- [ ] Tidak ada external billing link.

**Konten & minor**
- [ ] Content rating sesuai.
- [ ] Iklan family-safe.
- [ ] Tidak ada loot box/gambling.
- [ ] Tidak ada tekanan beli ke anak.
- [ ] Leaderboard global dibatasi untuk < 13 tahun.
- [ ] Display name difilter; tanpa foto/URL/nomor telepon.

**Leaderboard & kompetisi**
- [ ] Semua pacer berlabel "Pacer" + ikon bot.
- [ ] Pacer tidak memakai nama/foto orang nyata.
- [ ] Pacer tidak punya status online, bio, atau DM.
- [ ] Pacer tidak muncul di Friends.
- [ ] Tidak ada jual peringkat/boost/slot.
- [ ] Skor divalidasi server; replay untuk top 10.
- [ ] Opt-out dan anonim berfungsi.
- [ ] Report/block berfungsi; rate limit report.
- [ ] Kill switch leaderboard diuji.
- [ ] Screenshot marketing menampilkan label pacer jika ada.

**Aksesibilitas**
- [ ] Colorblind mode diuji.
- [ ] Reduced motion diuji.
- [ ] Screen reader menu diuji.
- [ ] Touch target ≥ 48dp.
- [ ] Tidak ada flashing berbahaya.

**Teknis**
- [ ] Crash-free ≥ 99,5% di internal test.
- [ ] Offline core berfungsi.
- [ ] Timezone harian diuji.
- [ ] Save migration diuji.
- [ ] Tidak ada secret di repo.
- [ ] Build signed dan diuji di device low-end.

**AI**
- [ ] Kode AI sudah direview manusia.
- [ ] Tidak ada kode/aset tanpa lisensi.
- [ ] Klaim AI sudah diverifikasi.
- [ ] Prompt injection tidak memengaruhi output.

---

## 12. Incident Response

| Insiden | Langkah pertama | Eskalasi |
|---|---|---|
| Iklan tidak pantas muncul | Screenshot, catat ad unit/network, matikan unit | AdMob support, review filter |
| Policy strike | Baca email, hentikan fitur terkait, ajukan banding dengan bukti | Legal/compliance |
| Data breach | Rotasi kredensial, hentikan endpoint, audit akses | Founder + counsel + notifikasi jika wajib |
| Keluhan pembelian | Cek receipt, refund sesuai kebijakan | Play Console support |
| Aset mirip game lain | Hentikan distribusi aset, ganti, dokumentasikan | Legal |
| Bug monetisasi | Matikan fitur, refund/compensate, perbaiki | Producer |
| Komentar berbahaya di komunitas | Moderasi, simpan bukti, blokir | Community lead |
| Nama pemain tidak pantas | Sembunyikan nama, reset ke anonim, review report | Moderator |
| Pacer tidak berlabel karena bug | Matikan leaderboard, perbaiki label, audit | Tech lead + producer |
| Skor palsu masuk top 10 | Shadowban sementara, validasi replay, audit | Tech lead |
| Leaderboard down | Tampilkan cache + label, aktifkan kill switch | Tech lead |

**Prinsip:** containment dulu, komunikasi jujur, perbaikan, dokumentasi. Jangan menghapus bukti.

---

## 13. Sign-Off

| Area | Pemilik | Bukti |
|---|---|---|
| Desain & fairness | Design lead | GDD + playtest |
| Teknis & keamanan | Tech lead | Test report + review |
| Monetisasi & kebijakan | Producer/compliance | Checklist + red team |
| Privasi | Counsel/DPO | Privacy policy + data map |
| Merek & IP | Founder/counsel | Search report + provenance |
| Aksesibilitas | Design lead | Checklist + device test |
| Leaderboard & fair play | Producer + tech lead | Replay validation + pacer audit |

Rilis hanya boleh jalan jika semua sign-off ada. Jika ada yang belum, tunda — bukan abaikan.

---

## 14. Referensi (cari versi terbaru di situs resmi)

- Google Play Developer Program Policies (Ads, Families, Payments, User Data, Misrepresentation).
- AdMob Program Policies dan ad content rating.
- Google Play Data Safety.
- GDPR (EU/UK), COPPA (US), UU PDP No. 27/2022 (Indonesia).
- Kebijakan merek DJKI/USPTO/EUIPO.
- Pedoman aksesibilitas (WCAG 2.2) sebagai referensi, bukan kewajiban hukum.

Dokumen ini bukan nasihat hukum. Untuk keputusan berisiko tinggi, konsultasi dengan counsel.
