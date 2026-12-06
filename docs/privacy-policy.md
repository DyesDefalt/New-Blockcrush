# Privacy Policy — KuboSnap (`com.kubosnap.app`)
# Kebijakan Privasi — KuboSnap (`com.kubosnap.app`)

**Effective Date / Tanggal Berlaku:** `[RELEASE_DATE — e.g., 2026-MM-DD]`  
**Last Updated / Pembaruan Terakhir:** `2026-12-05` *(Pre-Release Legal Draft — review with qualified counsel and host at a live HTTPS URL such as `https://kubosnap.app/privacy` prior to Google Play production launch)*  
**Application:** KuboSnap (`com.kubosnap.app`)  
**Data Controller / Pengendali Data Pribadi:** `[DEVELOPER_LEGAL_ENTITY_NAME]`, `[REGISTERED_ADDRESS]`  
**Privacy Contact / Kontak Privasi:** `privacy@kubosnap.app` *(placeholder — replace with active monitored inbox prior to launch)*

---

## Language Navigation / Navigasi Bahasa
- [Part A: Privacy Policy (English)](#part-a-privacy-policy-english)
- [Part B: Kebijakan Privasi (Bahasa Indonesia — UU PDP No. 27/2022)](#part-b-kebijakan-privasi-bahasa-indonesia)

---

# Part A: Privacy Policy (English)

## 1. Overview & Scope

This Privacy Policy explains how **KuboSnap** (`com.kubosnap.app`, "we", "us", or "our") collects, uses, shares, retains, and protects data when you download or play KuboSnap on Android or supported web builds.

We design KuboSnap with **privacy by default**:
- You can play core Classic mode **offline without creating an account**.
- We do **not** collect your real name, email address, phone number, contacts, photos, private messages, or precise GPS location inside the game.
- We do **not** place personally identifiable information (PII) in analytics or crash logs.
- Personalized advertising requires your prior consent via the **Google User Messaging Platform (UMP)**.

This policy is designed to align with the **Google Play User Data Policy**, **Google Play Ads & Families Policies**, the **EU/UK General Data Protection Regulation (GDPR / UK GDPR)**, the **California Consumer Privacy Act / California Privacy Rights Act (CCPA / CPRA)**, the **U.S. Children's Online Privacy Protection Act (COPPA)**, and **Indonesia's Personal Data Protection Law (UU PDP No. 27 Tahun 2022)**.

---

## 2. Data We Collect & Why

| Data Category | Specific Data | Purpose | Legal Basis (GDPR / UU PDP) | Optional? |
|---|---|---|---|---|
| **Anonymous Player Identifier** | Firebase Anonymous UID (`players/{uid}`) | Enable optional Weekly League & Daily Challenge leaderboards, anti-cheat enforcement, and opt-out/deletion requests | Contract performance / Legitimate interest (Art. 6(1)(b)/(f) GDPR; UU PDP Art. 20(2)(b)/(f)) | Yes — offline play requires no UID |
| **Optional Leaderboard Display Name (UGC)** | Player-chosen display name (max 14 characters, automated profanity/URL/phone/impersonation filter); defaults to anonymous `Player-XXXX` | Display on public Weekly League and Daily Challenge leaderboards | Consent / Contract performance | Yes — defaults to anonymous; leaderboard opt-out available; disabled for under-13 users |
| **Gameplay & Competitive Activity** | Scores, lines cleared, rescue count, game mode, timestamps, and pseudonymous gameplay events | Core gameplay analytics, Weekly League & Daily Challenge rankings, economy balance | Consent (analytics) / Contract (leaderboard) | Leaderboard opt-out & analytics consent controls available |
| **Anti-Cheat Replay Data** | Deterministic `replayHash` and placement logs for submitted competitive leaderboard runs | Server-side replay verification and fraud/cheat prevention (never exposed publicly) | Legitimate interest (service integrity & fair play) | Required only when submitting competitive leaderboard runs |
| **Crash Logs & Diagnostics** | Crash stack traces, error codes, device model, OS version, language, app version | App stability, performance tuning, and bug fixing (zero PII) | Legitimate interest | Collected automatically when online |
| **Purchase History (IAP)** | Google Play Billing SKU IDs, purchase tokens, entitlement states (never payment card or bank details) | Deliver and restore in-app purchases (Remove Ads, cosmetic themes, coin packs) and prevent fraud | Contract performance / Legal obligation | Yes — only if you make an in-app purchase |
| **Advertising ID & Ad Diagnostics** | Android Advertising ID (AAID), ad impression/click events, coarse IP-derived country/region | Serve family-safe ads, enforce frequency caps, and (only with your consent) serve personalized ads | **Explicit Consent** via Google UMP (Art. 6(1)(a) GDPR; UU PDP Art. 20(2)(a)) | Yes — strictly consent-gated; declining consent serves non-personalized ads only |
| **Consent & Preference State** | UMP consent status, leaderboard opt-out flag, age-restriction flag, local game settings | Honor your privacy, ad, and accessibility preferences | Legal obligation / Consent | Stored locally and synced only where needed |

**Data We Never Collect:** Real names, email addresses (unless you voluntarily email our support address), phone numbers, address books, camera/microphone recordings, photos, precise GPS location, biometric data, health data, religious or political beliefs, or private chat messages (KuboSnap has no chat or direct messaging).

---

## 3. Third-Party SDK Partners

KuboSnap integrates only the following verified third-party SDKs, and our Google Play Data Safety disclosure matches their exact behavior:

1. **Google AdMob & Google User Messaging Platform (UMP)** (`google_mobile_ads`)
   - **Purpose:** Displays family-safe (`MaxAdContentRating.g`) interstitial ads at natural end-of-run breaks, menu banners, and optional rewarded ads; collects and honors user consent prior to initializing ad requests.
   - **Data Processed:** Advertising ID (consent-gated), coarse IP-derived location, device/app diagnostics, ad interaction events.
   - **Privacy Policy:** https://policies.google.com/privacy and https://support.google.com/admob/answer/6128543
2. **Google Firebase** (`firebase_core`, `firebase_auth`, `cloud_firestore`, `cloud_functions`, `firebase_analytics`, `firebase_remote_config`, `firebase_app_check`)
   - **Purpose:** Anonymous authentication, leaderboard storage & server-side Cloud Functions validation, PII-free product analytics, remote frequency-cap/kill-switch configuration, and Play Integrity anti-abuse attestation (App Check).
   - **Data Processed:** Anonymous UID, optional display name, scores, `replayHash`, pseudonymous app activity, device/OS metadata, App Check attestation tokens.
   - **Privacy Policy:** https://firebase.google.com/support/privacy
3. **Google Play Billing** (`in_app_purchase`)
   - **Purpose:** Processes all digital purchases (Remove Ads, cosmetic themes, coin packs) and restores non-consumable entitlements.
   - **Data Processed:** Order tokens, SKU IDs, purchase states handled directly by Google Play. We never receive your credit card, e-wallet, or bank account credentials.
   - **Privacy Policy:** https://payments.google.com/payments/apis-secure/get_legal_document?ldo=0&ldt=privacynotice

---

## 4. Advertising, Remove Ads & Consent Withdrawal

- **Consent Before Ads:** On first launch (and whenever required by region), Google UMP presents a consent prompt before AdMob initializes. If you decline personalized ads, KuboSnap requests **non-personalized ads only** (`nonPersonalizedAds: true`).
- **Family-Safe Ad Filtering:** KuboSnap configures `MaxAdContentRating.g` and blocks sensitive ad categories (gambling, adult content, alcohol, dating, politics).
- **Remove Ads Scope:** Purchasing **Remove Ads** removes forced interstitial and banner ads. Optional rewarded ads remain available if you choose to watch them, and can also be hidden via **Settings → Hide Optional Rewarded Ads** after purchasing Remove Ads.
- **How to Withdraw or Change Consent Anytime:**
  1. Open **KuboSnap → Settings → Privacy & Consent**.
  2. Select **Manage Ad Consent** to reopen the Google UMP form and switch between personalized and non-personalized ads.
  3. Toggle **Opt Out of Leaderboards** to remove your profile from public Weekly League and Daily rankings while keeping offline play.
  4. You may also reset or delete your Android Advertising ID at any time via Android system settings (**Settings → Privacy → Ads**).

---

## 5. Children's Privacy (COPPA, Google Play Families & UU PDP)

KuboSnap is designed for a general audience aged **13 and older** (or the applicable digital consent age in your jurisdiction), while maintaining family-safe defaults:
- We do **not** knowingly collect personal information from children under 13 (or under the applicable age of parental consent under GDPR / UU PDP) without verifiable parental consent.
- For users identified as **under 13**:
  - **Personalized / behavioral advertising is strictly disabled** (non-personalized, family-safe `G`-rated ads only).
  - **Global leaderboards and public custom display names are disabled** (gameplay remains private/anonymous).
  - There is **no chat, no direct messaging, no user comments, and no photo uploads**.
- If you are a parent or guardian and believe your child has provided personal data (for example, by typing personal details into a display name or emailing support), contact `privacy@kubosnap.app` immediately and we will promptly delete the data.

---

## 6. Data Retention Windows

We retain data only for as long as necessary for the stated purpose (`docs/10-leaderboard-and-competitive.md` §10 & `docs/05-safety-guardrails.md` §6):

| Data Type | Retention Period | Notes |
|---|---|---|
| **Weekly League Scores & Cohort Entries** | **12 months** | Automatically pruned/archived after 12 months |
| **Daily Challenge Leaderboard Entries** | **90 days** | Automatically purged after 90 days |
| **Moderation & Abuse Reports** | **12 months** | Used to review reports and prevent harassment |
| **Firebase Analytics Events** | **14 months** | Pseudonymous aggregate telemetry; zero PII |
| **Anti-Cheat Ban Records** | **As needed to enforce ban** | Minimal pseudonymous UID / audit hash retained only to prevent repeat evasion |
| **Local Save Data & Preferences** | **Until app uninstall or manual clear** | Stored locally on your device |

---

## 7. Security & International Data Transfers

- **Encryption in Transit:** All communication with Firebase, AdMob, and Google Play Billing is encrypted using HTTPS/TLS.
- **Access Controls:** Firestore security rules deny all direct client writes to scores, player profiles, and ban lists; all competitive writes pass through authenticated, App Check-verified Cloud Functions.
- **International Transfers:** Our cloud infrastructure partners (Google Firebase / Google AdMob) may process data on servers located outside Indonesia, the EEA, or the UK (including the United States and Singapore). Transfers are protected by appropriate safeguards, including Standard Contractual Clauses (SCCs), Google Cloud Data Processing Addenda, and compliance with **Article 56 of Indonesia UU PDP No. 27/2022**.
- **Breach Notification:** In the event of a personal data security breach that poses a risk to users, we will notify affected users and relevant supervisory authorities within statutory deadlines (including **72 hours / 3×24 hours** under GDPR Article 33 and UU PDP Article 46).

---

## 8. Your Rights & Data Deletion Instructions

Depending on your jurisdiction (**GDPR/UK GDPR**, **CCPA/CPRA**, **Indonesia UU PDP No. 27/2022**), you have the right to:
- **Access** a copy of your data and know how it is processed;
- **Rectify / Correct** inaccurate data (e.g., update or clear your display name);
- **Erase / Delete** your profile, display name, and leaderboard entries;
- **Withdraw Consent** at any time without affecting prior lawful processing;
- **Opt Out of "Sharing" / Cross-Context Behavioral Advertising** (CCPA/CPRA) via **Settings → Privacy & Consent**;
- **Restrict or Object** to certain processing and request **Data Portability** where applicable;
- **Non-Discrimination:** We will never penalize you, degrade core gameplay, or block access for exercising your privacy rights;
- **Lodge a Complaint** with your local data protection authority (e.g., Indonesia's PDP supervisory authority, EU DPA, UK ICO, or California CPPA).

### How to Request Data Deletion

1. **In-App Deletion (Fastest):**
   - Open **KuboSnap → Settings → Privacy & Data → Delete Account & Leaderboard Data**.
   - Confirm deletion. This immediately removes your Firestore player profile, custom display name, and active leaderboard entries, signs out/deletes your anonymous Firebase UID, and clears local save data if selected.
2. **Email / Web Request:**
   - Send an email to `privacy@kubosnap.app` with subject `"KuboSnap Data Deletion Request"` and include your anonymous Support ID (found in **Settings → About / Support ID**).
   - We verify ownership via your Support ID and complete deletion within **30 days** (or shorter where mandated by UU PDP / GDPR).
   - *Note:* Anonymized anti-cheat audit hashes or legally mandated transaction records (such as Google Play purchase receipts retained by Google) cannot be used to identify you personally and are retained only where strictly required by law or abuse prevention.

---

## 9. Changes to This Policy & Contact

We may update this Privacy Policy when we add features, update SDKs, or reflect legal changes. The "Last Updated" date at the top will be revised, and material changes will be communicated in-app prior to taking effect.

- **Privacy & Deletion Requests:** `privacy@kubosnap.app`
- **General Support & Appeals:** `support@kubosnap.app`

---

# Part B: Kebijakan Privasi (Bahasa Indonesia)

*(Ringkasan & ketentuan lengkap yang selaras dengan **Undang-Undang Republik Indonesia Nomor 27 Tahun 2022 tentang Pelindungan Data Pribadi / UU PDP**, Kebijakan Data Pengguna Google Play, GDPR, CCPA, dan COPPA.)*

## 1. Ruang Lingkup & Prinsip Privasi

Kebijakan Privasi ini menjelaskan bagaimana **KuboSnap** (`com.kubosnap.app`, "kami") mengumpulkan, menggunakan, membagikan, menyimpan, dan melindungi data saat Anda mengunduh atau memainkan KuboSnap.

Prinsip kami adalah **privasi secara bawaan (*privacy by default*)**:
- Mode inti Classic dapat dimainkan secara **offline tanpa membuat akun**.
- Kami **tidak** mengumpulkan nama asli, email, nomor telepon, daftar kontak, foto, pesan pribadi, atau lokasi GPS presisi di dalam game.
- Kami **tidak** memasukkan informasi pengenal pribadi (*PII*) ke dalam analitik atau laporan crash.
- Iklan terpersonalisasi hanya dijalankan setelah mendapatkan **persetujuan eksplisit** melalui **Google User Messaging Platform (UMP)**.

## 2. Data yang Dikumpulkan & Dasar Pemrosesan (Pasal 20 UU PDP)

1. **ID Pemain Anonim (`Firebase Anonymous UID`):** Diperlukan hanya jika Anda berpartisipasi pada fitur online (Liga Mingguan, Daily Challenge, opt-out, penghapusan data).
2. **Nama Tampilan Opsional (*Display Name*):** Maksimal 14 karakter, default anonim (`Player-XXXX`), disaring secara otomatis dari kata kasar/URL/nomor telepon/impersonasi. Ditampilkan secara publik di leaderboard kecuali Anda memilih opt-out atau berusia di bawah 13 tahun.
3. **Aktivitas Permainan & Anti-Cheat:** Skor, jumlah baris, jumlah rescue, mode permainan, event analitik pseudonim, serta `replayHash` / log penempatan untuk validasi server-side (tidak pernah ditampilkan ke publik).
4. **Diagnostik & Laporan Crash:** Log error, model perangkat, versi OS, dan performa aplikasi tanpa PII untuk menjaga stabilitas.
5. **Riwayat Pembelian (IAP):** Token dan SKU dari **Google Play Billing** untuk memverifikasi dan memulihkan pembelian (Remove Ads, tema kosmetik, paket koin). Kami tidak pernah menerima nomor kartu kredit atau kredensial rekening bank Anda.
6. **Advertising ID (AAID) & Lokasi Perkiraan (dari IP):** Dikumpulkan dan dibagikan kepada mitra iklan **hanya jika Anda memberikan persetujuan melalui UMP**. Jika ditolak, hanya iklan non-personalisasi ramah keluarga (`G`) yang ditampilkan.

## 3. Mitra SDK Pihak Ketiga

- **Google AdMob & Google UMP (`google_mobile_ads`):** Pengelolaan persetujuan iklan dan penayangan iklan ramah keluarga (`MaxAdContentRating.g`).
- **Google Firebase (`Auth` anonim, `Firestore`, `Cloud Functions`, `Analytics`, `Remote Config`, `App Check`):** Autentikasi anonim, leaderboard tervalidasi server, analitik tanpa PII, konfigurasi jarak jauh, dan proteksi Play Integrity.
- **Google Play Billing (`in_app_purchase`):** Pemrosesan pembayaran resmi Google Play dan pemulihan pembelian (*Restore Purchases*).

## 4. Perlindungan Anak (Di Bawah 13 Tahun / COPPA & UU PDP Pasal 25)

KuboSnap ditujukan untuk usia **13 tahun ke atas** dengan setelan ramah keluarga:
- Kami tidak secara sengaja mengumpulkan data pribadi anak di bawah 13 tahun tanpa persetujuan orang tua/wali yang sah.
- Untuk pengguna yang teridentifikasi berusia **< 13 tahun**: iklan terpersonalisasi/behavioral **dimatikan sepenuhnya** (hanya iklan non-personalisasi rating `G`), dan **leaderboard global serta nama tampilan publik dinonaktifkan**.
- Tidak ada fitur chat, pesan langsung (DM), komentar publik, atau unggah foto.

## 5. Jangka Waktu Retensi Data

- **Skor & entri Liga Mingguan:** **12 bulan**.
- **Entri Daily Challenge:** **90 hari**.
- **Laporan moderasi:** **12 bulan**.
- **Event Firebase Analytics:** **14 bulan**.
- **Catatan ban anti-cheat:** Disimpan seperlunya untuk menegakkan pencegahan kecurangan (hanya hash/UID pseudonim).
- **Data simpan lokal:** Tersimpan di perangkat Anda hingga aplikasi dihapus atau data dibersihkan.

## 6. Hak Subjek Data Pribadi (Pasal 5–13 UU PDP) & Cara Penghapusan Data

Sesuai UU PDP No. 27/2022, Anda memiliki hak untuk:
- Mendapatkan informasi kejelasan identitas, dasar pemrosesan, dan tujuan penggunaan data;
- Mengakses, melengkapi, dan memperbaiki data Anda (termasuk mengganti/menghapus nama tampilan);
- **Menghapus atau memusnahkan** data pribadi Anda;
- **Menarik kembali persetujuan** pemrosesan iklan/analitik kapan saja melalui **Settings → Privacy & Consent**;
- Mengajukan keberatan atau menunda/membatasi pemrosesan data serta mengajukan pengaduan ke otoritas pelindungan data pribadi.

**Cara Menarik Persetujuan & Menghapus Data:**
- **Penarikan Persetujuan:** Buka **Settings → Privacy & Consent → Manage Ad Consent** untuk membuka ulang formulir UMP, atau aktifkan **Opt Out of Leaderboards**. Setelah membeli Remove Ads, Anda juga dapat menonaktifkan iklan berhadiah opsional di Settings.
- **Penghapusan Data di Aplikasi:** Buka **Settings → Privacy & Data → Delete Account & Leaderboard Data** untuk menghapus profil Firestore, nama tampilan, entri leaderboard, dan UID anonim Anda.
- **Permintaan via Email:** Kirim email ke `privacy@kubosnap.app` dengan subjek `"Permintaan Penghapusan Data KuboSnap"` disertai Support ID anonim Anda (dari **Settings → About**). Permintaan diproses sesuai batas waktu UU PDP (paling lambat 30 hari, atau lebih cepat sesuai ketentuan berlaku).

## 7. Keamanan, Transfer Lintas Negara & Pemberitahuan Kebocoran Data

- Seluruh transmisi data dienkripsi menggunakan HTTPS/TLS dan dilindungi aturan keamanan Firestore + App Check.
- Pemrosesan cloud melalui Google Firebase/AdMob dapat melibatkan transfer data lintas negara dengan perlindungan kontraktual dan teknis yang setara sesuai **Pasal 56 UU PDP No. 27/2022**.
- Apabila terjadi kegagalan pelindungan data pribadi, kami akan menyampaikan pemberitahuan tertulis dalam waktu paling lambat **3×24 jam** sesuai **Pasal 46 UU PDP No. 27/2022**.

## 8. Kontak

- **Privasi & Penghapusan Data:** `privacy@kubosnap.app`
- **Dukungan & Banding Fair Play:** `support@kubosnap.app`
