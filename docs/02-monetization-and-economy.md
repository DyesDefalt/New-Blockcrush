# KuboSnap — Monetization & Economy

Versi: 0.2 (`KuboSnap` / `com.kubosnap.app`)  
Dokumen terkait: [`01-game-design-document.md`](01-game-design-document.md), [`05-safety-guardrails.md`](05-safety-guardrails.md), [`08-store-listing-and-aso.md`](08-store-listing-and-aso.md)

---

## 1. Prinsip Monetisasi

1. **Game harus tetap utuh tanpa membayar.** Semua konten inti (Classic, Daily Challenge) bisa dimainkan gratis. IAP membeli kenyamanan dan kosmetik, bukan kemenangan.
2. **Iklan adalah tamu, bukan tuan.** Tidak ada iklan di tengah permainan, tidak ada iklan yang menutupi board, dan tidak ada iklan yang tidak bisa ditutup.
3. **Rewarded itu sukarela.** Reward harus jelas sebelum tonton, dan selalu ada alternatif non-iklan (koin yang bisa didapat gratis).
4. **Transparan.** "Remove Ads" berarti menghilangkan iklan paksa (interstitial & banner). Rewarded ad tetap tersedia sebagai opsi, dan itu dijelaskan di toko.
5. **Tidak ada dark pattern.** Tanpa fake urgency, tanpa loot box, tanpa pay-to-continue yang escalating, tanpa energy gate.
6. **Aman untuk minor.** Iklan family-safe, tanpa behavioral targeting untuk anak, pembelian lewat konfirmasi toko, dan tidak ada tekanan belanja.

**Yang kami jual.**

| Kategori | Contoh | Kenapa etis |
|---|---|---|
| Kenyamanan | Remove Ads | Menghilangkan gangguan, bukan menjual keunggulan |
| Kosmetik | Tema, partikel, palet | Tidak mengubah gameplay atau leaderboard |
| Percepatan progres | Koin untuk rescue/tema | Bisa didapat gratis; tidak menjual skor |
| Dukungan | Starter pack, season pass kosmetik | Nilai jelas, tanpa randomized reward |

**Yang tidak kami jual.** Blok spesifik, skor, posisi leaderboard, "luck boost", loot box, gacha, revive berulang dengan harga naik, atau akses ke Daily Challenge.

---

## 2. Peta Iklan

### 2.1 Format & penempatan

| Format | Penempatan | Trigger | Cap | Catatan |
|---|---|---|---|---|
| **Interstitial** | Akhir run (setelah result muncul) | Run selesai, bukan game over instan | 1 per 180 detik; maks 2/sesi; maks 6/hari | Tidak muncul di 3 run pertama; tidak di Daily Challenge |
| **Rewarded — Rescue** | Game over | Pemain menekan "Tonton iklan" | 1/run | Alternatif 250 koin selalu tersedia |
| **Rewarded — Double coins** | Layar result | Pemain menekan "Double" | 1/run | Nilai reward ditampilkan sebelum tonton |
| **Rewarded — Daily gift** | Home | Pemain membuka gift | 3/hari | 50 koin per tonton |
| **Rewarded — Daily retry** | Daily result | Pemain ingin attempt tambahan | 1/hari | Attempt tambahan tidak masuk leaderboard utama (masuk "practice") |
| **Banner** | Home, Shop, Settings | Saat layar dibuka | Tidak di gameplay/result | Adaptive anchored; bisa dimatikan total jika mengganggu |
| **App Open** | Cold start | — | **Tidak dipakai di MVP** | Merusak first impression; evaluasi ulang setelah soft launch |
| **Native** | — | — | Tidak dipakai | Tidak cocok dengan estetika puzzle |

**Aturan keras.**
- Tidak ada iklan saat `AWAIT_PLACEMENT`, `PLACING`, atau `RESOLVING`.
- Tidak ada iklan yang muncul < 2 detik setelah pemain menekan tombol (harus ada jeda natural).
- Tidak ada iklan di layar consent, tutorial, atau purchase flow.
- Interstitial tidak boleh muncul jika pemain baru saja menonton rewarded ad (< 90 detik).
- Interstitial tidak boleh muncul jika pemain baru saja melakukan pembelian (< 24 jam).
- Semua iklan harus punya tombol close yang jelas dan berfungsi.
- Jika iklan gagal dimuat, game lanjut tanpa error; jangan retry loop yang mengganggu.

### 2.2 Logika keputusan interstitial

```text
canShowInterstitial():
  if !consentGranted: return false
  if removeAdsEntitled: return false
  if sessionIndex == 0: return false
  if runsCompleted < 3: return false
  if mode == DAILY_CHALLENGE: return false
  if now - lastInterstitialAt < 180s: return false
  if now - lastRewardedAt < 90s: return false
  if now - lastPurchaseAt < 24h: return false
  if interstitialsThisSession >= 2: return false
  if interstitialsToday >= 6: return false
  if !interstitialLoaded: return false
  return true
```

Simpan `interstitialsToday` dan `lastInterstitialAt` di storage lokal + remote config; reset harian pada 00:00 waktu lokal.

### 2.3 Reward yang tersedia

| Reward | Nilai | Biaya | Frekuensi | Alternatif |
|---|---|---|---|---|
| Rescue | Lanjut run | Rewarded ad | 1/run | 250 koin |
| Double run coins | 2× koin run (maks +50) | Rewarded ad | 1/run | — |
| Daily gift | 50 koin | Rewarded ad | 3/hari | Hadiah login gratis |
| Daily retry | 1 attempt practice | Rewarded ad | 1/hari | — |
| Theme trial | 24 jam akses tema | Rewarded ad | 1/hari | Beli tema |

**Aturan reward.**
- Jangan pernah mengurangi reward inti untuk memaksa menonton iklan.
- Jangan menawarkan reward yang tidak bisa diklaim karena bug; jika gagal, berikan reward cadangan dan log error.
- Tampilkan "Iklan · 30 detik" atau estimasi durasi jika diketahui.
- Reward diberikan lewat server callback bila memungkinkan; jika offline, antrekan dan verifikasi saat online.

---

## 3. Katalog IAP

Mata uang toko: IDR untuk Indonesia, USD untuk pasar global. Harga di bawah adalah **hipotesis awal**, bukan harga final.

| SKU | Tipe | Harga ID (IDR) | Harga US (USD) | Isi | Catatan |
|---|---|---|---:|---:|---|---|
| `remove_ads` | Non-consumable | 39.000 | 2,99 | Hilangkan interstitial + banner | Rewarded tetap opsional; jelaskan di toko |
| `remove_ads_bundle` | Non-consumable | 59.000 | 4,99 | Remove Ads + 1.000 koin + 1 tema | One-time, nilai jelas |
| `coins_500` | Consumable | 15.000 | 0,99 | 500 koin | Entry pack |
| `coins_1500` | Consumable | 39.000 | 2,99 | 1.650 koin (+10%) | Mid pack |
| `coins_4000` | Consumable | 89.000 | 6,99 | 5.000 koin (+25%) | Whale-friendly, tetap tanpa pay-to-win |
| `theme_sunset` | Non-consumable | 29.000 | 1,99 | Tema Sunset | Juga bisa dibeli 2.500 koin |
| `theme_neon` | Non-consumable | 29.000 | 1,99 | Tema Neon | Juga bisa dibeli 2.500 koin |
| `theme_bundle` | Non-consumable | 69.000 | 4,99 | Semua tema berbayar | Diskon vs beli satuan |
| `starter_pack` | Non-consumable | 29.000 | 1,99 | 800 koin + tema eksklusif | Muncul setelah run ke-5, sekali seumur akun |
| `season_pass` | Non-consumable | 49.000 | 3,99 | Track kosmetik 30 hari | Post-MVP; tanpa gameplay advantage |

**Aksesibilitas tidak dijual.** Mode buta warna dan tema Monochrome gratis untuk semua pemain. Yang dijual adalah tema kosmetik lain (Sunset, Neon) dan bundle-nya.

**Aturan IAP.**
- Harga harus terlihat sebelum konfirmasi; tidak ada biaya tersembunyi.
- Gunakan Google Play Billing. Tidak ada link pembayaran eksternal.
- Restore purchase wajib tersedia di Settings.
- Untuk produk konsumabel, acknowledge pembelian tepat setelah sukses.
- Untuk non-consumable, validasi receipt di server (Google Play Developer API) sebelum memberi entitlement.
- Jangan menampilkan popup beli saat pemain sedang frustrasi (setelah game over) kecuali itu rescue dengan alternatif koin.
- Tidak ada "limited time offer" palsu. Jika ada diskon, harus benar-benar berakhir.
- Tidak ada loot box atau randomized paid reward.
- Aksesibilitas (mode buta warna, reduced motion) tidak boleh berbayar.

**Remove Ads—definisi yang jujur.**
- Yang dihilangkan: interstitial dan banner.
- Yang tetap: rewarded ad opsional (karena pemain memilih untuk mendapatkan reward).
- Di toko tulis: "Hilangkan iklan paksa. Iklan berhadiah tetap opsional." Jangan tulis "100% bebas iklan" jika rewarded masih ada.
- Jika pemain menginginkan benar-benar tanpa iklan, sediakan toggle "Matikan rewarded ads" di Settings setelah membeli Remove Ads.

---

## 4. Ekonomi Koin

### 4.1 Sumber (faucet)

| Sumber | Jumlah | Frekuensi | Catatan |
|---|---:|---|---|
| Selesai run | `floor(score / 100)`, cap 50 | Setiap run | Run 5.000 skor = 50 koin |
| Daily Challenge | 100 | 1/hari | +50 jika top 50% |
| Daily login | 25–300 | Harian, siklus 7 hari | Lihat GDD |
| Misi harian | 30–80 per misi | 3/hari | Total ±150 |
| Misi mingguan | 100 per misi | 3/minggu | Total 300 |
| Achievement | 100–500 | One-time | 20 achievement |
| Rewarded gift | 50 | 3/hari | Opsional |
| Double coins | +50 maks | 1/run | Opsional |
| **Hadiah liga mingguan** | 25–900 | 1/season | Berdasarkan tier + rank; dibayar otomatis |

**Estimasi pemain engaged per hari:** 5 run × 30 = 150; daily 100; misi 150; rewarded 100 → **±500 koin/hari**.
Hadiah liga menambah ±50–150 koin/hari bila diamortisasi; ini tetap di bawah sink tema, sehingga tidak menciptakan inflasi berlebihan.

### 4.2 Sink

| Sink | Harga | Catatan |
|---|---:|---|
| Rescue | 250 koin | Alternatif rewarded ad |
| Tema | 2.000–4.000 koin | Bisa juga dibeli dengan uang |
| Variasi partikel | 500–1.500 koin | Kosmetik murni |
| Reroll misi | 100 koin | Maks 1/hari |

**Target waktu unlock:** tema pertama dalam 4–8 hari bermain aktif. Ini cukup untuk terasa sebagai tujuan, tidak terlalu cepat hingga tidak ada yang dibeli.

### 4.3 Prinsip keseimbangan

- Koin tidak boleh menjadi syarat untuk bermain. Jika koin habis, pemain tetap bisa main Classic dan Daily.
- Rescue adalah satu-satunya pembelian yang memengaruhi run, dan selalu ada alternatif gratis (iklan) atau gratis (main lagi).
- Tidak ada konversi koin ke uang atau sebaliknya.
- Tidak ada "koin hangus" atau expiry.
- Tidak ada iklan yang memberi koin dalam jumlah besar sampai membuat ekonomi inflasi; cap rewarded 150 koin/hari.
- Hadiah liga dibayar sekali per season, idempoten, dan tidak bisa diklaim ulang.
- Peringkat liga tidak bisa dibeli, di-boost, atau dipengaruhi iklan.

---

## 5. Proyeksi Revenue (Ilustrasi)

Semua angka di bawah adalah **contoh perhitungan**, bukan janji. eCPM sangat bervariasi berdasarkan geo, musim, format, dan kualitas traffic.

### 5.1 Formula

```text
Ad revenue per DAU = Σ (impressions per DAU × eCPM / 1000)
IAP revenue per DAU = (conversion rate × ARPPU) / 30
Total ARPDAU = ad ARPDAU + IAP ARPDAU
```

### 5.2 Skenario 10.000 DAU (Indonesia-heavy)

| Komponen | Impresi/DAU | eCPM (USD) | Revenue/hari |
|---|---:|---:|---:|
| Interstitial | 1,8 | 2,00 | $36,00 |
| Rewarded | 1,2 | 6,00 | $72,00 |
| Banner | 1,5 | 0,40 | $6,00 |
| **Total iklan** | | | **$114,00** |

IAP: asumsi 1% DAU membeli per bulan dengan ARPPU $4,00 → 100 pembeli × $4 / 30 = **$13,33/hari**.

**Total ± $127/hari (± $3.800/bulan) untuk 10.000 DAU.** ARPDAU iklan ± $0,0114; total ARPDAU ± $0,0127.

### 5.3 Sensitivitas

| Skenario | ARPDAU | 10.000 DAU/bulan |
|---|---:|---:|
| Konservatif (eCPM rendah, cap ketat) | $0,008 | ± $2.400 |
| Basis | $0,0127 | ± $3.800 |
| Optimis (global mix, eCPM naik) | $0,025 | ± $7.500 |

**Kesimpulan praktis.** Monetisasi iklan saja tidak akan membiayai UA berbayar agresif di Indonesia kecuali CPI sangat rendah. Fokus awal: organik, retention, dan Remove Ads. Jangan scale paid UA sebelum LTV > CPI.

### 5.4 Rumus LTV sederhana

```text
LTV = Σ (retention_day_n × ARPDAU) + IAP LTV
Payback = CPI / ARPDAU_harian
```

Jika CPI Indonesia $0,10–$0,30 dan ARPDAU $0,0127, payback iklan saja > 8–24 hari. Karena itu, jangan mengandalkan iklan untuk menutup UA; optimalkan D1/D7 dan conversion Remove Ads.

---

## 6. A/B Testing

| # | Hipotesis | Variabel | Metrik utama | Guardrail |
|---|---|---|---|---|
| 1 | Cap 3 interstitial/sesi menaikkan revenue tanpa merusak retensi | 2 vs 3 per sesi | ARPDAU | D1, rating, uninstall |
| 2 | Rescue via koin lebih disukai daripada iklan | Default rescue: koin vs iklan | Rescue rate, revenue | Retensi, keluhan |
| 3 | Harga Remove Ads Rp 29.000 vs Rp 49.000 | Harga | Conversion, revenue | Refund, rating |
| 4 | 3 vs 5 run bebas iklan | FTUE ad-free runs | D1, D7 | ARPDAU |
| 5 | Banner di menu menaikkan revenue | Banner on/off | ARPDAU | Session length, rating |
| 6 | Double coins setelah run menaikkan opt-in | Placement result vs home | Opt-in rate | Retensi |

**Aturan eksperimen.**
- Satu eksperimen monetisasi per cohort pada satu waktu.
- Minimal 7 hari atau sample size yang cukup; jangan hentikan karena noise.
- Selalu ada holdout 5–10%.
- Eksperimen yang menurunkan D1 > 3 pp atau rating > 0,2 dihentikan.
- Semua eksperimen lewat review etika (`docs/05`).

---

## 7. Kepatuhan & Keamanan

### 7.1 Google Play

- **Ads policy:** tidak ada iklan disruptif, tidak ada full-screen ad yang muncul tanpa konteks, rewarded harus opt-in dan reward jelas, tidak ada iklan yang meniru UI sistem.
- **Families policy:** jika app diarahkan ke anak-anak, hanya family-safe ads, tanpa personalized ads, tanpa interest-based advertising. Untuk MVP, posisikan app untuk 13+ dan tetap filter iklan family-safe.
- **Payments policy:** digital goods wajib lewat Google Play Billing.
- **Data safety:** deklarasikan device/advertising ID, app activity, purchase history, diagnostics; jelaskan sharing dengan ad partners.
- **Misrepresentation:** jangan klaim "no ads" jika masih ada rewarded ads; jangan klaim fitur yang tidak ada.

### 7.2 Privasi

- Consent Management Platform (Google UMP) sebelum inisialisasi ad SDK.
- EEA/UK/Swiss: consent untuk personalized ads; tolak = non-personalized.
- Indonesia: UU PDP No. 27/2022 — consent, minimization, deletion request.
- COPPA: jika ada indikasi pengguna < 13, jangan gunakan behavioral targeting.
- Privacy policy harus menyebut ad partners (AdMob, mediator, dll.) dan cara opt-out.
- Jangan mengirim PII ke analytics. `user_id` hanya pseudonymous.

### 7.3 Iklan & minor

- Set `maxAdContentRating` ke G/PG.
- Blokir kategori iklan: gambling, dating, alcohol, politik, konten dewasa.
- Tidak ada iklan yang meminta data pribadi.
- Jika app masuk Families program, matikan personalized ads sepenuhnya.
- Tidak ada tekanan belanja di UI yang menyasar anak.

### 7.4 Anti-fraud

- Jangan memicu iklan palsu atau auto-click.
- Hormati `npa=1` saat consent ditolak.
- Validasi reward callback; jangan beri reward dari client callback tanpa verifikasi jika memungkinkan.
- Monitor invalid traffic; blokir device yang anomali.
- Jangan memakai "ad stacking" atau refresh banner terlalu cepat.

---

## 8. Checklist Implementasi

### Ads
- [ ] `AdService` interface dengan implementasi AdMob + fake service untuk test.
- [ ] Consent (UMP) sebelum SDK init; fallback non-personalized.
- [ ] Preload interstitial setelah result, bukan saat gameplay.
- [ ] Frequency cap tersimpan lokal + remote config.
- [ ] Tombol close berfungsi; test dengan test ads.
- [ ] Error state: iklan gagal → game lanjut, tidak ada crash.
- [ ] Analytics: request, fill, impression, click, reward, error.
- [ ] Remove Ads entitlement dicek sebelum setiap request.
- [ ] Test di device low-end dan koneksi lambat.

### IAP
- [ ] Produk terdaftar di Play Console (internal testing).
- [ ] Purchase flow, pending purchase, cancel, error.
- [ ] Acknowledge consumable; restore non-consumable.
- [ ] Server validation (Cloud Function) + idempotency.
- [ ] Entitlement tersimpan lokal dan disinkronkan.
- [ ] Harga tampil dari Play Billing, bukan hardcoded.
- [ ] Test akun license tester.
- [ ] Refund/cancel handling.

### Ekonomi
- [ ] Semua reward lewat satu `RewardService` (tidak ada magic number tersebar).
- [ ] Cap harian diuji.
- [ ] Tidak ada double claim (idempotency).
- [ ] Simpan waktu reset harian di timezone lokal.
- [ ] Audit log untuk perubahan koin.
- [ ] Hadiah liga dibayar sekali per season; idempoten.
- [ ] Pacer tidak menerima hadiah, koin, atau entitlement.
- [ ] Tidak ada SKU yang menjual peringkat, boost, atau slot leaderboard.

---

## 9. Hal yang Harus Dihindari

- Interstitial setelah setiap run tanpa cap.
- "Watch ad to continue" sebagai satu-satunya opsi.
- Reward yang lebih kecil jika pemain tidak menonton iklan (kecuali memang opt-in).
- Popup beli setelah game over.
- Harga coret palsu.
- Bundle yang mengaburkan isi.
- "Remove ads" yang masih menampilkan banner.
- Iklan yang tidak bisa ditutup atau tombol close palsu.
- Personalisasi iklan untuk anak-anak.
- Menggunakan rasa takut kehilangan streak untuk mendorong pembelian.
- Menjual peringkat, boost skor, atau "kesempatan masuk top 3".
- Menampilkan iklan atau penawaran khusus di dalam leaderboard.
- Memakai pacer untuk menciptakan kesan palsu bahwa game sudah ramai.
