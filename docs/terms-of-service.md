# Terms of Service — KuboSnap (`com.kubosnap.app`)
# Ketentuan Layanan — KuboSnap (`com.kubosnap.app`)

**Effective Date / Tanggal Berlaku:** `[RELEASE_DATE — e.g., 2026-MM-DD]`  
**Last Updated / Pembaruan Terakhir:** `2026-12-05` *(Pre-Release Legal Draft — review with qualified counsel and host at a live HTTPS URL such as `https://kubosnap.app/terms` prior to Google Play production launch)*  
**Application:** KuboSnap (`com.kubosnap.app`)  
**Provider / Penyedia Layanan:** `[DEVELOPER_LEGAL_ENTITY_NAME]`, `[REGISTERED_ADDRESS]`  
**Support & Appeals / Dukungan & Banding:** `support@kubosnap.app` *(placeholder — replace with active monitored inbox prior to launch)*

---

## Language Navigation / Navigasi Bahasa
- [Part A: Terms of Service (English)](#part-a-terms-of-service-english)
- [Part B: Ketentuan Layanan (Bahasa Indonesia)](#part-b-ketentuan-layanan-bahasa-indonesia)

---

# Part A: Terms of Service (English)

## 1. Acceptance of Terms & Eligibility

By downloading, installing, or playing **KuboSnap** (`com.kubosnap.app`, the "Game" or "Service"), you agree to these Terms of Service ("Terms") and acknowledge our [Privacy Policy](privacy-policy.md). If you do not agree to these Terms, do not install or use the Game.

KuboSnap is intended for users aged **13 years or older** (or the minimum digital consent age in your country). If you are under the age of majority in your jurisdiction, you confirm that your parent or legal guardian has reviewed and agreed to these Terms on your behalf, including any in-app purchases made through Google Play.

---

## 2. Limited License & Intellectual Property

Subject to your compliance with these Terms, we grant you a **limited, revocable, non-exclusive, non-transferable, non-sublicensable license** to download, install, and play KuboSnap on a compatible device solely for your personal, non-commercial entertainment.

All rights, title, and interest in and to KuboSnap — including source code, procedural graphics, faceted icons, UI design, procedurally synthesized audio, game text, trademarks (`KuboSnap`), and trade dress — remain the exclusive property of the developer or its licensors. Open-source software libraries included in KuboSnap remain subject to their respective permissive licenses (accessible in-app via **Settings → Open Source Licenses**).

---

## 3. Virtual Items, Coins, Cosmetic Themes & Remove Ads

### 3.1 Google Play Billing Exclusivity
All paid digital items in KuboSnap (such as **Remove Ads**, cosmetic **Themes**, and **Coin Packs**) are billed and processed exclusively through **Google Play Billing**. We do not use external payment links for digital goods. Prices are displayed in your local currency by Google Play before you confirm any purchase.

### 3.2 Nature of Virtual Items
- Virtual coins, cosmetic themes, seasonal badges, and in-game entitlements are **licensed virtual items**, not property.
- They have **no real-world monetary value**, are **non-transferable**, cannot be exchanged or redeemed for cash or legal tender, and may not be sold, traded, or gifted outside the Game.
- Virtual coins earned or purchased do not expire while the Service remains active.

### 3.3 Honest Scope of "Remove Ads"
- Purchasing **Remove Ads** removes all **forced ads** (end-of-run interstitial ads and menu banner ads).
- **Optional Rewarded Ads** (such as watching a voluntary ad for a Rescue, Double Coins, or Daily Gift) remain available by your explicit choice. If you prefer to hide optional rewarded ads as well, you may enable the **Hide Optional Rewarded Ads** toggle in **Settings** after purchasing Remove Ads.
- We do not sell pay-to-win items, loot boxes, gacha, superior block draws, or leaderboard rank boosts. Rescue always has a free-to-earn coin alternative (250 coins).

### 3.4 Refunds & Restoring Purchases
- All purchases are final and non-refundable **except as provided under Google Play's Refund Policy or mandatory local consumer protection laws**.
- Non-consumable entitlements (such as Remove Ads and purchased cosmetic themes) can be restored on devices signed into the same Google Play account via **Settings → Restore Purchases**.

---

## 4. Optional Leaderboards, Display Names (UGC) & Pacers

### 4.1 Anonymous Default & Optional Display Name Rules
- Core Classic mode can be played offline with no leaderboard account.
- If you join the optional **Weekly League** or **Daily Challenge** leaderboard, your default identity is anonymous (`Player-XXXX`) with a preset geometric avatar.
- You may optionally set a custom display name (**maximum 14 characters**). KuboSnap has **no chat, no direct messages (DM), no public comments, and no photo uploads**.
- Your display name is User-Generated Content (UGC) and **must not** contain:
  1. Profanity, slurs, hate speech, harassment, or sexually explicit language;
  2. URLs, website links, social handles, phone numbers, email addresses, or personal contact details;
  3. Impersonation of KuboSnap staff, other players, celebrities, or `"Pacer"` bots;
  4. Unlawful, infringing, or deceptive text.

### 4.2 Moderation, Reporting & Blocking
- Automated filters screen display names before saving. Because automated filtering cannot guarantee 100% prevention of every inappropriate name before review, KuboSnap provides a **Report** button and a **Block** option on leaderboard entries.
- We review submitted reports and may reset offending display names to anonymous (`Player-XXXX`), issue warnings, or temporarily/permanently remove offending accounts from public leaderboards.
- You may opt out of public leaderboards at any time via **Settings → Privacy & Consent → Opt Out of Leaderboards** (opted-out players retain offline play and normal run rewards, but are not eligible for Weekly League prizes).
- Users identified as **under 13** have global leaderboards and public custom display names disabled.

### 4.3 Pacer Bot Transparency
During low-population periods or cold-start cohorts, Weekly League cohorts may include practice bots clearly marked with a bot icon and the **`"Pacer"`** label. Pacers use static seasonal target scores, never impersonate real players, never appear in Friends leaderboards, never receive prizes, and are progressively replaced as organic players join.

---

## 5. Fair Play, Anti-Cheat, Replay Validation & Appeals

### 5.1 Prohibited Conduct
You agree not to:
- Tamper with memory, game state, device clocks, or network traffic to falsify scores or virtual currency;
- Use modified binaries/APKs, bots, macros, or automated solvers to generate leaderboard runs;
- Bypass or attempt to defeat Firebase App Check (Play Integrity), server rate limits, or Firestore security rules;
- Exploit bugs or unintended mechanics for unfair competitive advantage (please report bugs responsibly to `support@kubosnap.app`);
- Reverse engineer, decompile, or extract source code except to the limited extent expressly permitted by mandatory applicable law.

### 5.2 Server-Side Validation & Enforcement
All competitive leaderboard scores are validated server-side via Cloud Functions, including theoretical maximum sanity checks, rate limiting, and **deterministic replay validation** (`seed + placements`) for top-10 and flagged submissions. Runs that fail legality or replay verification are rejected. Verified cheating or repeated abuse may result in score removal, shadowbanning from public leaderboards, or permanent leaderboard suspension without refund of unrelated virtual items.

### 5.3 Fair Play Appeal Process
If you believe your score rejection, display-name reset, or leaderboard ban was made in error:
1. Email `support@kubosnap.app` with the subject `"KuboSnap Fair Play Appeal"`.
2. Include your anonymous Support ID (from **Settings → About**), app version, game mode (`Classic` or `Daily`), and approximate date/time of the run.
3. Our team will review your request against server-side replay and audit logs and respond within a target of **7 business days**. Decisions after audit review are final, without prejudice to your statutory consumer rights.

---

## 6. Service Availability, Updates & Termination

We may update, rebalance, temporarily suspend (including via leaderboard kill switches during maintenance), or discontinue online features of KuboSnap to maintain security, fairness, and compatibility. Core offline Classic gameplay does not depend on continuous server availability. We may suspend or terminate your access to online services if you materially breach these Terms.

---

## 7. Disclaimers, Limitation of Liability & Consumer Rights Notice

To the fullest extent permitted by applicable law, KuboSnap is provided **"as is"** and **"as available"** without warranties of uninterrupted or error-free operation. To the extent permitted by law, we are not liable for indirect, incidental, or consequential damages, and our aggregate liability for claims arising out of the Game will not exceed the total amount you actually paid to us via Google Play in the twelve (12) months preceding the claim.

> [!IMPORTANT]
> **Mandatory Consumer Rights Notice:** Nothing in these Terms excludes, restricts, or waives any non-waivable statutory consumer rights, warranties, or remedies granted to you under applicable mandatory law — including **Indonesian Law No. 8 of 1999 on Consumer Protection (UU Perlindungan Konsumen)**, EU/UK consumer protection directives, or applicable U.S. state consumer laws. If any provision of these Terms conflicts with mandatory consumer law in your country, that mandatory law prevails.

---

## 8. Governing Law, Changes & Contact

- **Changes to Terms:** We may revise these Terms periodically. Material changes will be notified in-app before taking effect; continued use after the effective date constitutes acceptance.
- **Governing Law:** Subject to mandatory local consumer protections in your country of residence, these Terms are governed by the laws of `[GOVERNING_JURISDICTION — e.g., Republic of Indonesia]`.
- **Contact & Takedown / IP Inquiries:** `support@kubosnap.app` (Privacy inquiries: `privacy@kubosnap.app`).

---

# Part B: Ketentuan Layanan (Bahasa Indonesia)

## 1. Penerimaan Ketentuan & Kelayakan

Dengan mengunduh, memasang, atau memainkan **KuboSnap** (`com.kubosnap.app`, "Game" atau "Layanan"), Anda menyetujui Ketentuan Layanan ini serta [Kebijakan Privasi](privacy-policy.md) kami. KuboSnap ditujukan untuk pengguna berusia **13 tahun ke atas**; pengguna di bawah usia dewasa menurut hukum setempat wajib mendapatkan persetujuan dan pengawasan orang tua/wali.

## 2. Lisensi Terbatas & Kekayaan Intelektual

Kami memberikan Anda **lisensi terbatas, dapat dicabut, non-eksklusif, dan tidak dapat dipindahtangankan** untuk memainkan KuboSnap secara pribadi dan non-komersial. Seluruh kode sumber, karya visual geometris, ikon, audio prosedural, antarmuka, dan merek `KuboSnap` adalah hak milik eksklusif pengembang. Pustaka open-source tunduk pada lisensinya masing-masing (dapat dilihat di **Settings → Open Source Licenses**).

## 3. Item Virtual, Koin, Tema Kosmetik & Remove Ads

- **Google Play Billing:** Seluruh pembelian digital (Remove Ads, tema kosmetik, paket koin) diproses secara eksklusif melalui **Google Play Billing** tanpa tautan pembayaran eksternal.
- **Sifat Item Virtual:** Koin virtual, tema, dan badge **tidak memiliki nilai uang tunai**, **tidak dapat dipindahtangankan**, dan tidak dapat ditukar menjadi uang atau diperjualbelikan.
- **Ruang Lingkup Jujur "Remove Ads":** Pembelian Remove Ads menghilangkan semua **iklan paksa** (interstitial akhir ronde dan banner di menu). **Iklan berhadiah (Rewarded Ads)** tetap tersedia secara sukarela atas pilihan Anda, dan dapat disembunyikan melalui tombol pengaturan (**Settings**) setelah membeli Remove Ads. Tidak ada loot box, gacha, atau pay-to-win; fitur Rescue selalu memiliki alternatif 250 koin gratis.
- **Pengembalian Dana & Pemulihan Pembelian:** Pengembalian dana mengikuti Kebijakan Pengembalian Dana Google Play dan hukum perlindungan konsumen yang berlaku. Item non-consumable dapat dipulihkan melalui **Settings → Restore Purchases**.

## 4. Leaderboard Opsional, Nama Tampilan (UGC) & Transparansi Pacer

- Identitas bawaan bersifat anonim (`Player-XXXX`); nama tampilan kustom bersifat opsional dengan batas **maksimal 14 karakter**. KuboSnap **tidak menyediakan chat, DM, komentar publik, atau unggah foto**.
- **Aturan Nama Tampilan:** Dilarang mengandung kata kasar/ujaran kebencian, URL/tautan, nomor telepon/email/kontak pribadi, atau penyamaran (impersonasi) terhadap staf, pemain lain, maupun bot `"Pacer"`.
- **Moderasi, Laporan & Blokir:** Kami menerapkan filter otomatis serta tombol **Laporkan (Report)** dan **Blokir (Block)**. Pelanggaran dapat mengakibatkan reset nama ke anonim, suspensi sementara, atau ban permanen dari leaderboard publik. Anda dapat melakukan opt-out kapan saja melalui Settings. Leaderboard global dinonaktifkan bagi pengguna di bawah 13 tahun.
- **Transparansi Pacer:** Saat jumlah pemain di cohort masih sedikit, Liga Mingguan dapat diisi oleh bot latihan yang selalu berikon bot dan berlabel **`"Pacer"`**. Pacer tidak menyamar sebagai manusia, tidak menerima hadiah, dan digantikan saat pemain organik bertambah.

## 5. Fair Play, Validasi Replay & Prosedur Banding

- **Perilaku Terlarang:** Dilarang memodifikasi memori/APK, memalsukan skor/waktu, menggunakan bot/solver otomatis, mengakali Firebase App Check atau rate limit, maupun mengeksploitasi bug.
- **Validasi Replay Server-Side:** Seluruh skor liga dan harian divalidasi di server, termasuk simulasi ulang deterministik (*replay validation*) untuk skor top-10 dan skor yang ditandai. Kecurangan yang terverifikasi dapat berakibat penolakan skor, shadowban, atau penghapusan dari leaderboard publik.
- **Banding (Appeal):** Jika Anda merasa terjadi kesalahan penolakan skor atau ban, kirim email ke `support@kubosnap.app` dengan subjek `"Banding Fair Play KuboSnap"` disertai Support ID anonim (dari **Settings → About**), versi aplikasi, mode permainan, dan perkiraan waktu bermain. Kami akan meninjau log audit server dan merespons dalam target **7 hari kerja**.

## 6. Ketersediaan Layanan, Batasan Tanggung Jawab & Hak Konsumen Wajib

Layanan disediakan sebagaimana adanya (*"as is"*). Mode offline Classic tetap dapat dimainkan meskipun fitur leaderboard sedang pemeliharaan.

> [!IMPORTANT]
> **Pemberitahuan Hak Konsumen:** Tidak ada ketentuan dalam dokumen ini yang menghapus, mengurangi, atau mengesampingkan hak wajib konsumen berdasarkan peraturan perundang-undangan yang berlaku, termasuk **Undang-Undang Republik Indonesia Nomor 8 Tahun 1999 tentang Perlindungan Konsumen** serta hukum perlindungan konsumen wajib di yurisdiksi Anda.

## 7. Perubahan Ketentuan & Kontak

Kami dapat memperbarui Ketentuan Layanan ini sewaktu-waktu dengan pemberitahuan di dalam aplikasi untuk perubahan material. Hubungi `support@kubosnap.app` untuk dukungan, banding Fair Play, atau laporan hak kekayaan intelektual, dan `privacy@kubosnap.app` untuk pertanyaan privasi.
