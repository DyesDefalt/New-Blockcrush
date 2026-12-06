# KuboSnap — Leaderboard & Competitive System

Versi: 1.1 (`KuboSnap` / `com.kubosnap.app`)  
Status: desain siap implementasi, tervalidasi pada build MVP Gate A  
Dokumen terkait: [`01-game-design-document.md`](01-game-design-document.md), [`02-monetization-and-economy.md`](02-monetization-and-economy.md), [`05-safety-guardrails.md`](05-safety-guardrails.md), [`06-technical-spec.md`](06-technical-spec.md)

---

## 1. Tujuan & Prinsip

**Tujuan.** Memberi alasan kompetitif yang sehat untuk kembali setiap minggu, tanpa membuat pemain merasa dihakimi, tanpa pay-to-win, dan tanpa memalsukan social proof.

**Prinsip.**
1. **Kompetisi, bukan tekanan.** Peringkat adalah cermin usaha, bukan hukuman.
2. **Adil.** Skor divalidasi server; tidak ada pembelian yang memengaruhi peringkat.
3. **Transparan.** Entri bot/pacer diberi label jelas. Tidak ada akun palsu yang menyamar sebagai manusia.
4. **Privasi dulu.** Nama tampilan opsional, bisa anonim, bisa opt-out.
5. **Aman.** Tanpa chat, tanpa DM, tanpa komentar publik. Hanya nama + skor.
6. **Bertahap.** Cold start memakai pacer; saat pemain organik cukup, pacer diganti dan akhirnya dimatikan.

---

## 2. Ringkasan Sistem

| Leaderboard | Tujuan | Reset | Peserta | Hadiah |
|---|---|---|---|---|
| **Weekly League** | Kompetisi utama, retensi mingguan | Senin 00:00 UTC+7 | Cohort 50 pemain per tier | Koin, badge, kosmetik |
| **Daily Challenge** | Tantangan harian dengan seed sama | 00:00 UTC+7 setiap hari | Global, top 100 + persentil | Koin |
| **Friends** | Bragging rights dengan teman | Tidak reset | Opt-in via Play Games | Tanpa hadiah |
| **Hall of Fame** (post-MVP) | Rekor tertinggi sepanjang masa | Tidak reset | Global top 100 | Badge |

**Yang tidak ada:** chat, komentar, DM, kirim hadiah, follow, atau feed sosial. Ini menjaga permukaan moderasi tetap kecil.

---

## 3. Weekly League

### 3.1 Season & cohort

- Season: **Senin 00:00 – Minggu 23:59 WIB (UTC+7)**.
- Cohort: **50 pemain** dengan tier yang sama.
- Tier: **Bronze → Silver → Gold → Platinum → Diamond**.
- Pemain baru ditempatkan setelah 3 run pertama (placement), berdasarkan skor terbaik:
  - 0–4.999 → Bronze
  - 5.000–14.999 → Silver
  - 15.000–29.999 → Gold
  - 30.000–49.999 → Platinum
  - 50.000+ → Diamond
- Jika cohort belum penuh, pemain berikutnya mengisi slot kosong. Jika season tersisa < 48 jam, pemain masuk season berikutnya.
- Pemain yang tidak menyelesaikan satu run pun tetap di tier yang sama (tidak degradasi otomatis), tetapi tidak mendapat hadiah.

### 3.2 Skor & tie-breaker

**Skor liga = skor terbaik dari satu run** selama season, bukan akumulasi. Ini mengurangi grind dan membuat pemain kasual tetap kompetitif.

**Tie-breaker (berurutan):**
1. Skor lebih tinggi.
2. Waktu submit lebih awal (server timestamp).
3. Rescue lebih sedikit.
4. Lines cleared lebih banyak.
5. Hash UID (stabil, hanya untuk determinisme).

**Aturan submit:**
- Hanya run mode Classic yang masuk liga.
- Practice dan Daily tidak masuk liga mingguan.
- Jika pemain submit skor lebih rendah, tidak menimpa skor terbaik.
- Rescue diperbolehkan; jumlah rescue menjadi tie-breaker.
- Server adalah sumber kebenaran untuk skor dan waktu.

### 3.3 Promosi & degradasi

| Posisi akhir | Aksi |
|---|---|
| 1–10 | Promosi ke tier berikutnya (Diamond tetap) |
| 11–40 | Tetap |
| 41–50 | Degradasi (Bronze tetap) |
| Tidak aktif | Tetap, tanpa hadiah |

- Tie di batas promosi/degradasi diselesaikan dengan tie-breaker.
- Pemain yang promosi mendapat badge tier baru.
- Degradasi tidak menghapus kosmetik atau badge yang sudah dimiliki.

### 3.4 Hadiah

Hadiah diberikan saat season berakhir; koin dikreditkan otomatis, badge/kosmetik masuk inventory.

| Tier | Rank 1 | Rank 2–3 | Rank 4–10 | Rank 11–40 | Rank 41–50 |
|---|---:|---:|---:|---:|---:|
| Bronze | 150 | 100 | 75 | 50 | 25 |
| Silver | 250 | 175 | 125 | 75 | 40 |
| Gold | 400 | 300 | 200 | 100 | 50 |
| Platinum | 600 | 450 | 300 | 150 | 75 |
| Diamond | 900 | 700 | 450 | 200 | 100 |

- Top 3 mendapat badge eksklusif season (kosmetik, bukan power).
- Top 10 mendapat variasi partikel season.
- Hadiah tidak bisa dibeli, tidak memengaruhi gameplay, dan tidak bisa ditukar uang.
- Pemain yang opt-out dari leaderboard tidak mendapat hadiah liga (tetap dapat hadiah run biasa).

### 3.5 Edge case

| Kasus | Perilaku |
|---|---|
| Submit saat season baru saja berakhir | Ditolak dengan pesan "Season telah berakhir"; skor masuk season berikutnya jika dimainkan setelah reset |
| Dua pemain skor sama, waktu sama | Tie-breaker rescue, lines, hash |
| Pemain pindah timezone | Season mengikuti UTC+7; UI menampilkan countdown lokal |
| App offline saat submit | Antre; submit saat online; jika season berakhir, entry ditolak |
| Pemain ganti nama | Nama di leaderboard ikut berubah (display name join), bukan snapshot |
| Pemain di-ban | Hilang dari leaderboard; skor diarsipkan untuk audit |
| Cohort kurang dari 10 pemain | Pacer mengisi; jika pacer dimatikan, tampilkan "cohort kecil" |
| Pemain tidak aktif | Tetap di tier, tidak dapat hadiah |

---

## 4. Daily Challenge Leaderboard

- Seed harian yang sama untuk semua pemain (lihat GDD §3.5).
- **1 attempt scored per hari**; practice tidak masuk leaderboard.
- Peringkat: skor tertinggi, tie-breaker waktu submit lebih awal, lalu rescue lebih sedikit.
- Tampilan: top 100 global + persentil pemain ("Top 12%").
- Hadiah: 100 koin jika skor ≥ 1.000; +50 koin jika top 50%.
- Anti-cheat: replay validation untuk top 10 dan skor yang mencurigakan.
- Reset: 00:00 UTC+7; hasil final setelah 5 menit grace period untuk submit yang terlambat.

---

## 5. Friends Leaderboard

- Opt-in melalui Play Games Services (atau backend teman jika tersedia).
- Menampilkan skor terbaik teman, bukan live status.
- Tanpa notifikasi "temanmu mengalahkanmu"; hanya update saat pemain membuka tab.
- Tanpa hadiah; hanya bragging rights.
- Jika tidak ada teman, tampilkan empty state + tombol invite, bukan teman palsu.

---

## 6. UX

### 6.1 Home card

```text
┌─────────────────────────────────────┐
│  LIGA MINGGUAN        ⏳ 2h 14m      │
│  Gold · Rank #7 / 50                │
│  🥇 Pacer-01   42.300               │
│  🥈 Andi       38.900               │
│  🥉 Sari       35.100               │
│  [ Lihat Liga ]                     │
└─────────────────────────────────────┘
```

- Rank dan tier terlihat tanpa membuka layar.
- Countdown ke reset.
- Top 3 mini-podium.
- CTA besar.

### 6.2 Leaderboard screen

- Tabs: **League · Daily · Friends**.
- Header: tier, season countdown, fair-play note.
- Podium top 3 (avatar, nama, skor).
- List 50 baris: rank, avatar, nama, skor, badge; baris "You" di-highlight dan dipin.
- Pacer: ikon bot + label "Pacer"; tidak memakai foto manusia.
- Footer: "Cara peringkat dihitung" + "Laporkan pemain".
- Pull to refresh; cache 30 detik.
- Reduced motion: tanpa animasi rank change.

### 6.3 Empty & error state

| State | Tampilan |
|---|---|
| Belum ada run | "Mainkan 1 run untuk masuk liga." |
| Cohort kosong, pacer off | "Liga sedang diisi. Coba lagi nanti." |
| Offline | Data cache + label "Terakhir diperbarui …" |
| Gagal load | Retry + tidak menampilkan data palsu |
| Season berakhir | "Season baru dimulai. Lihat hasil kemarin." |

### 6.4 Aksesibilitas

- Screen reader: "Peringkat 5 dari 50, Pacer-01, 42.300 poin."
- Jangan hanya mengandalkan warna untuk promosi/degradasi; gunakan ikon panah + teks.
- Target sentuh ≥ 48dp.
- Nama panjang dipotong dengan ellipsis; nama lengkap di tooltip.
- Kontras teks ≥ 4.5:1.

---

## 7. Backend Architecture

**Rekomendasi MVP: Firebase.**

```text
Client (Unity)
  │  submitRun(seed, placements, score, mode)
  ▼
Cloud Functions (HTTPS Callable + App Check)
  ├─ validate auth, rate limit, score sanity, replay
  ├─ write entry (only if better)
  ├─ update cohort rank cache
  └─ return rank + season state
  │
  ▼
Firestore
  ├─ players/{uid}
  ├─ seasons/{seasonId}
  ├─ cohorts/{cohortId}
  ├─ entries/{entryId}
  ├─ daily/{date}/entries/{uid}
  ├─ reports/{reportId}
  └─ bans/{uid}
```

### 7.1 Data model

```text
players/{uid}
  displayName: string (max 14, filtered)
  createdAt: timestamp
  countryCode: string? (optional, coarse)
  isBot: bool
  botProfile: map? { targetPercentile, label }
  banned: bool
  leaderboardOptOut: bool
  consentState: string

seasons/{seasonId}            // "2026-W49"
  startsAt: timestamp
  endsAt: timestamp
  status: "active" | "finalizing" | "closed"

cohorts/{cohortId}            // "{seasonId}_{tier}_{n}"
  seasonId: string
  tier: "bronze" | "silver" | "gold" | "platinum" | "diamond"
  memberCount: number
  createdAt: timestamp

entries/{entryId}             // "{seasonId}_{uid}"
  seasonId, cohortId, uid
  mode: "classic"
  score: number
  lines: number
  rescues: number
  durationMs: number
  submittedAt: timestamp (server)
  replayHash: string
  replayValidated: bool
  isBot: bool
  flagged: bool

daily/{date}/entries/{uid}
  date, uid, score, lines, rescues
  submittedAt, replayHash, replayValidated, isBot

reports/{reportId}
  reporterUid, targetUid, reason, createdAt, status

bans/{uid}
  reason, createdAt, expiresAt?, permanent
```

### 7.2 Cloud Functions

| Function | Trigger | Tugas |
|---|---|---|
| `submitRun` | Callable | Auth, App Check, rate limit, validasi skor, replay (top N/flagged), tulis entry jika lebih baik, kembalikan rank |
| `getLeaderboard` | Callable | Ambil top N + baris "me", cursor pagination, cache |
| `finalizeSeason` | Scheduled (Minggu 23:59 UTC+7) | Hitung rank, hadiah, promosi/degradasi, arsipkan |
| `seedPacers` | Scheduled/admin | Isi cohort kosong dengan pacer berlabel |
| `reportPlayer` | Callable | Simpan report, rate limit, moderasi |
| `setDisplayName` | Callable | Filter nama, cek panjang, simpan |
| `optOutLeaderboard` | Callable | Set flag, hapus dari tampilan publik |

**Aturan:**
- Client tidak pernah menulis skor langsung ke Firestore.
- `submittedAt` memakai server timestamp, bukan waktu device.
- `entryId` idempoten: satu entry per season per uid; update hanya jika skor lebih tinggi.
- `getLeaderboard` mengembalikan `isBot` agar UI bisa memberi label.
- `finalizeSeason` harus idempoten dan punya lock per season.

### 7.3 Security rules

```text
match /entries/{entryId} {
  allow read: if request.auth != null;
  allow write: if false; // hanya Cloud Function
}
match /players/{uid} {
  allow read: if request.auth != null;
  allow write: if false; // hanya Cloud Function
}
match /bans/{uid} {
  allow read, write: if false; // admin only
}
```

- Aktifkan Firebase App Check (Play Integrity untuk Android).
- Rate limit per uid + IP di function.
- Jangan mengekspos replay lengkap ke publik; hanya hash.

### 7.4 Index & performa

- Composite index: `entries(seasonId, cohortId, score DESC, submittedAt ASC)`.
- Daily: `daily/{date}/entries(score DESC, submittedAt ASC)`.
- Cohort 50 → query murah. Global top 100 → limit 100.
- Cache leaderboard 30–60 detik di CDN/memory; invalidasi saat submit finalize.
- Load test: 10.000 submit/menit (target awal), p95 < 500 ms.

---

## 8. Anti-Cheat

**Prinsip:** client tidak dipercaya. Skor harus bisa direproduksi.

| Lapisan | Mekanisme | Kapan |
|---|---|---|
| **Replay validation** | Server menjalankan ulang `seed + placements` dengan core deterministik; cocokkan skor | Top 10, flagged, rewards besar |
| **Score sanity** | Tolak skor > batas teoretis per jumlah placement; flag anomali statistik | Setiap submit |
| **Rate limit** | Maks 1 submit/30 detik, 60/hari per uid | Setiap submit |
| **App Check** | Play Integrity (Android), DeviceCheck (iOS) | Setiap callable |
| **Anomaly detection** | Skor vs durasi, lines per placement, rescue rate | Harian |
| **Shadowban** | Cheater melihat skor sendiri, tidak muncul di leaderboard publik | Setelah verifikasi |
| **Manual review** | Top 10 + report | Mingguan |
| **Appeal** | Email/form; audit log | Sesuai kebutuhan |

**Replay format:**
```json
{
  "seed": "18446744073709551615",
  "mode": "classic",
  "placements": [
    {"pieceId": "L4", "variant": 1, "x": 2, "y": 3},
    "..."
  ],
  "score": 12345,
  "lines": 42,
  "rescues": 0
}
```

- Server hanya menerima placement yang valid; jika ada satu langkah ilegal, seluruh run ditolak.
- Untuk MVP, replay validation bisa dijalankan async untuk top 10; entry langsung tampil dengan status "pending" sampai valid.
- Jangan menampilkan alasan ban secara detail; cukup "entri tidak memenuhi aturan".

---

## 9. Pacer System (Mock Leaderboard Users)

### 9.1 Aturan etika yang tidak bisa dinegosiasikan

**Pacer harus selalu berlabel jelas sebagai bot/pacer.** Tidak boleh:
- Menyamar sebagai manusia dengan nama/foto orang nyata.
- Menampilkan status online palsu.
- Mengirim friend request, DM, atau notifikasi.
- Memberi kesan bahwa game sudah punya banyak pemain manusia.
- Menerima hadiah, pembelian, atau interaksi sosial.

Alasannya: fake social proof adalah penipuan. Model high-safety akan menolak desain yang menyembunyikan bot, dan Google Play dapat menindak klaim menyesatkan. Pacer yang berlabel tetap memberi rasa kompetitif, tetapi jujur.

### 9.2 Nama & avatar

- Format: `Pacer-01`, `Pacer-02`, … atau nama tema + nomor: `Pacer Nova 03`.
- Avatar: bentuk geometris/ikon bot; bukan foto orang.
- Label di UI: ikon robot + teks "Pacer".
- Tidak ada country flag yang menyiratkan kebangsaan nyata; gunakan ikon netral.
- Tidak ada bio, status, atau "last seen".

### 9.3 Distribusi skor

- Target: mengisi persentil atas/menengah agar liga terasa hidup, tetapi pemain nyata bisa menang.
- Gunakan distribusi skor pemain nyata dari season sebelumnya jika tersedia; jika belum, baseline sintetis:
  - P10: 2.000
  - P25: 5.000
  - P50: 10.000
  - P75: 20.000
  - P90: 35.000
- Batas: **maksimal 1 pacer di top 3**, **maksimal 3 pacer di top 10**. Sisanya pemain nyata.
- Skor pacer statis per season (tidak bereaksi terhadap pemain, tidak rubber-banding).
- Jangan membuat pacer dengan skor mustahil atau tepat di atas personal best pemain.

### 9.4 Penempatan & lifecycle

| Fase | Kondisi | Perilaku |
|---|---|---|
| **Cold start** | Cohort < 20 pemain nyata | Isi hingga 30–40 slot dengan pacer berlabel |
| **Hybrid** | 20–44 pemain nyata | Kurangi pacer; pacer hanya mengisi slot kosong; maks 5 pacer/cohort |
| **Organic** | ≥ 45 pemain nyata | Hapus semua pacer dari cohort |
| **Off** | Global DAU ≥ 1.000 dan mayoritas cohort ≥ 30 nyata | Pacer dimatikan untuk cohort baru; cohort lama menyusul |

**Aturan transisi:**
- Evaluasi setiap hari.
- Kurangi `pacer_max_ratio` sebesar 10–20% per minggu saat kondisi organic mendekati.
- Jika cohort turun di bawah 10 pemain nyata (churn), pacer boleh diaktifkan kembali — dengan label.
- Saat pacer diganti, jangan kirim notifikasi "pemain keluar"; cukup update list.
- Jika pacer berada di top 3 dan diganti, animasi rank change tetap sopan.

### 9.5 Konfigurasi remote

| Key | Default | Fungsi |
|---|---|---|
| `leaderboard_enabled` | true | Kill switch |
| `pacer_mode` | `cold_start` | `cold_start` / `hybrid` / `off` |
| `pacer_max_ratio` | 0.8 | Maks rasio pacer per cohort |
| `pacer_min_real_players` | 45 | Ambang organic |
| `pacer_max_top3` | 1 | Maks pacer di top 3 |
| `pacer_max_top10` | 3 | Maks pacer di top 10 |
| `pacer_score_profile` | baseline | Profil persentil |
| `leaderboard_season_tz` | `Asia/Jakarta` | Timezone season |

**Label pacer tidak boleh dimatikan lewat config.** Ini hard-coded di UI. Config hanya mengatur jumlah, bukan visibilitas label.

### 9.6 Analytics pacer

- `pacer_impression` — berapa kali pacer terlihat.
- `pacer_replaced` — pacer diganti pemain nyata.
- `pacer_mode` — fase aktif.
- `cohort_real_fill_rate` — rasio pemain nyata.
- `leaderboard_empty_state` — seberapa sering empty state muncul.

### 9.7 Yang tidak boleh dilakukan

- Menggunakan nama seperti "Andi", "Sari", atau nama orang nyata tanpa label.
- Memakai foto profil manusia dari internet.
- Membuat pacer yang membalas komentar atau mengirim pesan.
- Menampilkan "Online 2 menit lalu".
- Menjual "slot leaderboard" atau boost.
- Menampilkan pacer di Friends leaderboard.
- Menyembunyikan label saat screenshot marketing.

---

## 10. Privasi, Identitas & Moderasi

**Identitas.**
- Default: nama anonim `Player-XXXX` (empat digit acak).
- Opsional: hubungkan Play Games untuk memakai persona.
- Nama maksimal 14 karakter; filter profanitas; larang URL, nomor telepon, atau impersonasi.
- Tidak ada upload foto; avatar dipilih dari preset.

**Opt-out.**
- Pemain bisa memilih "Jangan tampilkan saya di leaderboard".
- Tetap bisa melihat leaderboard; namanya diganti "Anonymous" atau tidak muncul.
- Tidak mendapat hadiah liga.

**Anak.**
- Jika pengguna teridentifikasi < 13 tahun: leaderboard global dimatikan; hanya friends (jika diizinkan) atau tidak sama sekali.
- Tanpa chat, tanpa DM, tanpa user-generated content selain nama.
- Tidak ada behavioral ads.

**Moderasi.**
- Tombol "Laporkan" di setiap baris (nama tidak pantas, cheating).
- Blokir pemain: tidak melihat namanya di leaderboard.
- Filter nama otomatis + review manual untuk report.
- Ban sementara/permanen; audit log.
- Tanpa komentar publik; tidak ada feed.

**Data.**
- Yang disimpan: uid, displayName, score, lines, rescues, timestamps, replayHash, isBot, flagged.
- Retensi: skor liga 12 bulan; daily 90 hari; report 12 bulan; ban sesuai kebutuhan.
- Deletion request: hapus profil dan entry; arsip anonim untuk audit.
- Data safety: deklarasikan nama tampilan, skor, dan interaksi leaderboard.

---

## 11. Batas Monetisasi

- **Tidak menjual peringkat, entry, atau boost skor.**
- **Tidak menjual "lihat siapa yang melihat profil".**
- **Tidak memakai iklan untuk menambah skor liga.**
- Hadiah liga hanya koin/kosmetik; tidak ada power.
- Remove Ads tidak memengaruhi leaderboard.
- Pacer tidak bisa dibeli, tidak bisa dikustomisasi dengan uang.
- Rewarded ad boleh menawarkan double koin hasil run, tetapi tidak menambah skor liga.

---

## 12. Analytics & KPI

| Metrik | Definisi | Target awal |
|---|---|---|
| Leaderboard participation | Pemain dengan ≥1 ranked run / DAU | ≥ 35% |
| Leaderboard view rate | Pemain yang membuka leaderboard / DAU | ≥ 25% |
| D7 participants | Retensi D7 pemain yang ikut liga vs tidak | +5 pp |
| Cohort fill rate | Slot terisi / 50 | ≥ 80% |
| Pacer ratio | Pacer / total entri | Turun ke 0 |
| Report rate | Report / 1.000 pemain | < 5 |
| Cheat flag rate | Entry flagged / total submit | < 1% |
| Season reward claim | Hadiah diklaim / eligible | ≥ 90% |
| Load p95 | Waktu getLeaderboard | < 500 ms |

**Guardrail:** jika participation naik tetapi D1 turun atau report rate naik, hentikan eksperimen dan audit.

---

## 13. Testing & QA

**Unit.**
- Comparator ranking (skor, waktu, rescue, lines, hash).
- Promosi/degradasi di batas.
- Hadiah per tier/rank.
- Filter nama.
- Perhitungan persentil.

**Integration.**
- Submit run → rank muncul.
- Submit skor lebih rendah → tidak menimpa.
- Season rollover → cohort baru, hadiah diberikan sekali.
- Timezone berubah → season tetap UTC+7.
- Offline submit → antre, lalu sukses/gagal dengan pesan jelas.
- Pacer diganti pemain nyata → list dan rank benar.
- Ban → hilang dari leaderboard.
- Opt-out → tidak muncul, tetap bisa lihat.

**Security.**
- Client memalsukan skor → ditolak.
- Replay tidak cocok → ditolak/flag.
- Rate limit → 429.
- App Check gagal → ditolak.
- Firestore rules → write langsung ditolak.

**Load.**
- 10.000 submit/menit; 100.000 read/menit.
- Cohort query p95 < 500 ms.
- Season finalize < 60 detik untuk 100.000 entry.

**UX.**
- Empty state, error state, offline cache.
- Screen reader.
- Nama panjang/profanitas.
- Reduced motion.

---

## 14. Rollout Plan

| Fase | Aksi | Gate |
|---|---|---|
| 0. Internal | Leaderboard dengan pacer berlabel, test anti-cheat | Tidak ada data palsu tak berlabel |
| 1. Soft launch | Cold start: pacer mengisi cohort | Participation ≥ 25%, report < 5/1k |
| 2. Hybrid | Pemain nyata mengisi; pacer berkurang | Cohort fill ≥ 80%, D7 tidak turun |
| 3. Organic | Pacer off untuk cohort baru | ≥ 45 nyata/cohort |
| 4. Scale | League + daily + friends | Load test lulus, cheat < 1% |

**Kill switch:** `leaderboard_enabled=false` → sembunyikan tab, tampilkan "Liga sedang istirahat"; core game tetap jalan.

---

## 15. Risiko

| Risiko | Dampak | Mitigasi |
|---|---|---|
| Pacer dianggap fake users | Kepercayaan hancur | Label wajib, tanpa nama/foto manusia |
| Cheat skor | Liga tidak adil | Replay validation, App Check, shadowban |
| Cohort sepi | Tidak kompetitif | Pacer, cohort size adaptif, gabung cohort |
| Toksisitas nama | Report tinggi | Filter, report, ban, tanpa chat |
| Privasi nama | Risiko hukum | Opt-out, anonim default, deletion |
| Beban server | Biaya/latensi | Cache, index, limit 50/100 |
| Timezone | Season kacau | Server UTC+7, countdown lokal |
| Hadiah inflasi | Ekonomi rusak | Cap hadiah, audit ekonomi |
| bots di top 3 terlalu sering | Frustrasi | Maks 1 pacer top 3, 3 top 10 |
| Screenshot marketing menipu | Policy | Screenshot harus menampilkan label pacer jika ada |

---

## 16. Checklist Implementasi

- [ ] Season & cohort diuji.
- [ ] Comparator tie-breaker diuji.
- [ ] Promosi/degradasi diuji.
- [ ] Hadiah diberikan sekali (idempoten).
- [ ] Submit hanya lewat Cloud Function.
- [ ] App Check aktif.
- [ ] Rate limit aktif.
- [ ] Replay validation untuk top 10.
- [ ] Shadowban & appeal.
- [ ] Pacer berlabel di UI.
- [ ] Pacer tidak punya nama/foto manusia.
- [ ] Pacer tidak mengirim notifikasi/pertemanan.
- [ ] Opt-out berfungsi.
- [ ] Filter nama berfungsi.
- [ ] Report & block berfungsi.
- [ ] Anak < 13 dibatasi.
- [ ] Data safety diperbarui.
- [ ] Load test lulus.
- [ ] Kill switch diuji.
- [ ] Screenshot marketing jujur.

---

## 17. Pertanyaan Terbuka

1. Apakah league perlu relegation di Bronze? (Rekomendasi: tidak.)
2. Apakah cohort 50 terlalu besar untuk pasar awal? (Bisa 30; uji.)
3. Apakah Daily leaderboard perlu hadiah top 100 atau cukup persentil?
4. Apakah Friends leaderboard perlu di MVP atau post-MVP?
5. Apakah perlu "league chat" atau emote? (Rekomendasi: tidak; risiko moderasi.)
6. Berapa lama data skor disimpan? (Rekomendasi: 12 bulan.)
7. Apakah pacer perlu "bermain" setiap hari atau statis per season? (Rekomendasi: statis.)
