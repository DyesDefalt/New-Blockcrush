# KuboSnap — Technical Specification

Versi: 0.2 (diselaraskan dengan `D-013`, `D-014`, `D-016`)  
Brand / Package: **KuboSnap** (`com.kubosnap.app`)  
Target: Android first (API 26+), Web, iOS later  
Engine MVP (`D-013`): **Flutter 3.50 + Flame 1.38 (pure-Dart core di `app/lib/core/`)** *(referensi pseudocode/C# awal dari draf Unity 6 LTS tetap ekuivalen 1:1 dengan implementasi Dart aktual — lihat [`11-implementation-plan.md`](11-implementation-plan.md) & [`12-build-report.md`](12-build-report.md))*  
Dokumen terkait: [`01-game-design-document.md`](01-game-design-document.md), [`02-monetization-and-economy.md`](02-monetization-and-economy.md), [`05-safety-guardrails.md`](05-safety-guardrails.md)

---

## 1. Keputusan Stack

**Pilihan MVP aktual (`D-013`): Flutter 3.50 + Flame 1.38 dengan pure-Dart core di `app/lib/core/`.** *(Draf pra-produksi awal sempat mengevaluasi Unity 6 LTS + C# sebagai opsi utama; lihat Decision Log `D-007` → `D-013` di [`README.md`](../README.md).)*

| Kebutuhan | Unity 6 | Godot 4 | Flutter + Flame |
|---|---|---|---|
| Ads/mediation (AdMob, AppLovin) | Matang, banyak plugin | Cukup, komunitas lebih kecil | Cukup, tapi kurang untuk game feel |
| IAP Google Play | Unity IAP + billing | Plugin komunitas | Plugin resmi |
| Firebase | SDK resmi | SDK komunitas | SDK resmi |
| 2D juice & tooling | Kuat | Sangat baik | Terbatas |
| Ukuran build | Lebih besar | Lebih kecil | Sedang |
| Kurva belajar | Sedang | Rendah | Rendah jika sudah Dart |
| Ekosistem hiring | Besar | Tumbuh | Besar untuk app, kecil untuk game |

**Alasan:** untuk game kasual yang monetisasinya bergantung pada ads dan IAP, stabilitas SDK dan ekosistem plugin lebih penting daripada ukuran build. Pada implementasi MVP (`D-013`), **Flutter + Flame** dipilih karena seluruh toolchain Android/Web, SDK resmi Google (`google_mobile_ads`, `in_app_purchase`, `firebase_*`), dan pure-Dart core (`BitMask64`) telah terverifikasi langsung.

**Keputusan yang harus dikunci sebelum coding:**
- Unity 6 LTS (bukan versi tech stream) — *superseded by `D-013` (Flutter `3.50.0` + Flame `1.38.2`)*.
- Render pipeline: URP 2D atau Built-in? Rekomendasi URP 2D untuk kontrol warna/lighting, tetapi Built-in lebih ringan untuk UI 2D sederhana. Untuk MVP, **URP 2D** dengan post-processing minimal (pada `D-013`: Flame 2D Canvas + pooled particles).
- UI: uGUI + TextMeshPro (bukan UI Toolkit) untuk MVP, karena lebih stabil untuk game (pada `D-013`: Flutter Material 3 + ARB localization).
- JSON: Newtonsoft.Json (Unity package) untuk save; bukan JsonUtility untuk struktur kompleks (pada `D-013`: `dart:convert` + atomic `.json`/`.bak`).
- Ads: AdMob + UMP, mediation ditambahkan setelah soft launch.
- Analytics: Firebase Analytics + Crashlytics + Remote Config.
- IAP: Google Play Billing (`in_app_purchase` + validasi receipt server-side).

---

## 2. Target Platform & Constraint

| Item | Nilai |
|---|---|
| Minimum Android | API 26 (Android 8.0) |
| Target Android | API 35 |
| Arsitektur | ARM64 + ARMv7 (AAB) |
| Orientasi | Portrait |
| Resolusi referensi | 1080 × 1920, safe area |
| Frame rate | 60fps target; 30fps minimum di low-end |
| Cold start | ≤ 2,5 detik di mid-range |
| Memori | ≤ 200 MB |
| Ukuran AAB | ≤ 60 MB |
| Offline | Core gameplay 100% offline |
| Bahasa | ID, EN (MVP) |

---

## 3. Arsitektur

```text
┌─────────────────────────────────────────────────────────┐
│             Flutter + Flame Layer (D-013)                │
│  Screens / Flame Scene / Pools / UI / Audio / Haptics    │
│                                                          │
│  ┌───────────────┐   events   ┌──────────────────────┐  │
│  │ AppController │───────────▶│ KuboSnapGame / UI    │  │
│  └───────┬───────┘            └──────────────────────┘  │
│          │ uses                                          │
│  ┌───────▼───────────────────────────────────────────┐  │
│  │        KuboSnap Core (`app/lib/core/`, pure Dart)  │  │
│  │  BitMask64 · BoardModel · PieceCatalog · Generator │  │
│  │  ScoreService · RunState · DeterministicRng        │  │
│  │  DailySeed · RescueService · ReplayLog             │  │
│  └───────────────────────────────────────────────────┘  │
│                                                          │
│  Services: Save · Analytics · Ads · IAP · RemoteConfig  │
│            Consent · Audio · Haptics · Clock · Leaderboard│
└─────────────────────────────────────────────────────────┘
```

**Aturan dependensi.**
- `KuboSnap` Core (`app/lib/core/`, setara `KuboSnap.Core`) **zero** import `package:flutter` (atau `UnityEngine` pada referensi C#).
- View boleh bergantung pada Core; Core tidak boleh bergantung pada View.
- Services berkomunikasi lewat interface (`app/lib/core/service_ports.dart`); implementasi nyata dan fake untuk test.
- Tidak ada singleton global kecuali bootstrap composition root.
- Event gameplay memakai callback/notifier sederhana; jangan over-engineer.

**Struktur modul (`D-013` aktual & pemetaan referensi):**
```text
app/lib/core/        (pure Dart, zero package:flutter — KuboSnap.Core)
app/lib/game/        (Flame 1.38 scene & pools — KuboSnap.Game, refs Core)
app/lib/ui/          (Flutter UI shell & l10n — KuboSnap.UI, refs Core, Game)
app/lib/services/    (Save, Ads, IAP, Firebase, Consent — KuboSnap.Services)
app/test/            (core/, game/, services/, ui/ — EditMode/PlayMode parity)
```

---

## 4. Core Domain Model

### 4.1 Board

Representasi: bitboard 64-bit untuk okupansi + array warna per sel.

```csharp
public sealed class BoardModel
{
    public const int Size = 8;
    private ulong _occupied;
    private readonly byte[] _color = new byte[Size * Size]; // 0 = empty

    public bool IsOccupied(int x, int y) =>
        (_occupied & (1UL << (y * Size + x))) != 0;

    public bool CanPlace(ulong mask) => (_occupied & mask) == 0;

    public void Place(ulong mask, byte color)
    {
        _occupied |= mask;
        for (int i = 0; i < 64; i++)
            if ((mask & (1UL << i)) != 0) _color[i] = color;
    }

    public ClearResult ClearFullLines()
    {
        ulong clearMask = 0;
        for (int y = 0; y < Size; y++)
        {
            ulong row = 0xFFUL << (y * Size);
            if ((_occupied & row) == row) clearMask |= row;
        }
        for (int x = 0; x < Size; x++)
        {
            ulong col = 0x0101010101010101UL << x;
            if ((_occupied & col) == col) clearMask |= col;
        }
        int cells = PopCount(clearMask);
        _occupied &= ~clearMask;
        for (int i = 0; i < 64; i++)
            if ((clearMask & (1UL << i)) != 0) _color[i] = 0;
        return new ClearResult(cells, CountLines(clearMask));
    }
}
```

**Catatan.**
- `ulong` aman di Unity ARM64/ARMv7. Untuk WebGL, bitwise 64-bit tidak didukung; jika target web ditambahkan, gunakan dua `uint` atau `byte[64]`.
- `PopCount` bisa memakai `System.Numerics.BitOperations.PopCount` jika tersedia; jika tidak, implementasi manual.
- Intersection baris/kolom otomatis dihitung sekali karena memakai bitmask union.
- `CountLines` menghitung jumlah baris penuh + kolom penuh, bukan jumlah sel.

### 4.2 Piece

```csharp
public readonly struct PieceDefinition
{
    public readonly string Id;          // "I2", "L4", ...
    public readonly int Width;
    public readonly int Height;
    public readonly ulong[] VariantMasks; // normalized, bit 0 = top-left
    public readonly int WeightA;
    public readonly int WeightB;
    public readonly int WeightC;
}

public readonly struct TrayPiece
{
    public readonly PieceDefinition Definition;
    public readonly int VariantIndex;
    public readonly byte ColorId;
    public bool IsPlaced;
}
```

- Variant (rotasi/mirror) dibuat saat build dan dideduplikasi.
- Mask dinormalisasi ke kiri-atas; saat placement, shift ke posisi board.
- Ukuran piece maksimal 3×3 (9 sel); mask muat di `ulong`.

### 4.3 RunState

```csharp
public sealed class RunState
{
    public BoardModel Board;
    public TrayPiece[] Tray;       // length 3
    public int Score;
    public int LinesCleared;
    public int Combo;
    public int Streak;
    public int Placements;
    public int RescuesUsed;
    public ulong Seed;
    public DeterministicRng Rng;
    public List<PlacementRecord> Replay;
}
```

### 4.4 Deterministic RNG

```csharp
public sealed class DeterministicRng
{
    private ulong _state;
    public DeterministicRng(ulong seed)
    {
        _state = seed == 0 ? 0x9E3779B97F4A7C15UL : seed;
    }
    public ulong NextU64()
    {
        _state ^= _state >> 12;
        _state ^= _state << 25;
        _state ^= _state >> 27;
        return _state * 2685821657736338717UL;
    }
    public int NextInt(int maxExclusive) =>
        (int)(NextU64() % (ulong)maxExclusive);
    public double NextDouble() =>
        (NextU64() >> 11) * (1.0 / 9007199254740992.0);
}
```

- Jangan memakai `UnityEngine.Random` untuk gameplay.
- Simpan seed + urutan placement untuk replay.
- Untuk distribusi yang benar-benar unbiased, gunakan rejection sampling; untuk bobot kecil, modulo bias dapat diabaikan tetapi harus didokumentasikan.

---

## 5. Algoritma

### 5.1 Placement

```text
TryPlace(piece, x, y):
  mask = piece.VariantMask << (y * 8 + x)
  if mask keluar board (width/height) → invalid
  if (board.Occupied & mask) != 0 → invalid
  board.Place(mask, piece.Color)
  result = board.ClearFullLines()
  score += Score(result, streak)
  update combo/streak
  mark piece placed
  if all tray placed → refill
  if no placement available → game over
```

**Validasi bounds:** karena mask sudah normalized, cek `x + width <= 8` dan `y + height <= 8` sebelum shift untuk menghindari wrap-around.

### 5.2 Clear & scoring

Sesuai GDD §3.5. Implementasi:

```text
lines = result.LineCount
cells = result.CellCount
if lines > 0:
    streak += 1
    combo = lines
    comboMult = 1 + 0.5 * (lines - 1)
    streakMult = min(1 + 0.1 * (streak - 1), 3.0)
    gain = round(10 * cells * comboMult * streakMult)
    if board.IsEmpty: gain += 300
else:
    streak = 0
    combo = 0
```

- Gunakan `long` untuk skor untuk menghindari overflow (walaupun realistis tidak tercapai).
- `round` memakai `MidpointRounding.AwayFromZero` agar konsisten.
- Tampilkan combo/streak dari state, bukan hitung ulang di UI.

### 5.3 Generator

```text
GenerateTray(board, score, rng, pityCount):
  weights = InterpolateWeights(score)
  for attempt in 1..20:
      tray = WeightedSample3(weights, rng)
      if AllSame(tray) → continue
      if !AnyPlaceable(tray, board) → continue
      if pityCount >= 4: ApplyPity(tray) // boost line-friendly shapes
      return tray
  // fallback
  fallback = SmallestPlaceable(board)
  return FillRandomAround(fallback, weights, rng)
```

**AnyPlaceable:** iterasi semua piece × variant × posisi; gunakan bitboard check. Untuk 3 piece × ~4 variant × 64 posisi = < 1.000 operasi; murah.

**Interpolasi weights:** tier A→B pada skor 0–2.500, B→C pada 2.500–10.000, lalu konstan. Normalisasi total bobot.

**Pity:** hanya menaikkan bobot bentuk yang membantu clear; jangan menjamin clear. Reset hitungan setelah clear.

**Anti-duplicate:** tolak tray dengan 3 bentuk dasar identik; dua boleh.

### 5.4 Rescue

```text
Rescue():
  if rescuesUsed >= 1: return false
  if score < 500: return false
  rows = FindTwoMostFilledRows(board)
  board.ClearRows(rows)
  tray = GenerateTray(board, score, rng, 0)
  rescuesUsed += 1
  return true
```

- `FindTwoMostFilledRows` menghitung popcount per baris; ties pilih baris paling bawah.
- Setelah clear, pastikan tray punya minimal satu placement; fallback ke `SmallestPlaceable`.
- Rescue tidak mengubah skor.

### 5.5 Daily seed

```text
date = DateTime.UtcNow.AddHours(7).ToString("yyyy-MM-dd")
hash = SHA256("kubosnap-v1:" + date)
seed = first 8 bytes as ulong
```

- Simpan `date` dan `seed` di save untuk mencegah perubahan timezone di tengah challenge.
- Daily challenge memakai seed yang sama untuk semua pemain.
- Jika pemain mengubah jam perangkat, challenge tetap mengikuti tanggal lokal saat pertama dibuka; server dapat memvalidasi jika leaderboard hadiah besar.

### 5.6 Hint (post-MVP)

- Evaluasi semua placement, skor dengan heuristik: clear > ruang kosong > sentralitas.
- Tampilkan satu kandidat terbaik; jangan otomatis menempatkan.
- Hint gratis 1×/run, lalu rewarded ad.
- Jangan memakai hint untuk mengubah RNG.

---

## 6. State Machine & Controller

`RunController` adalah penghubung antara Core dan View.

```text
States: Idle, Starting, AwaitingPlacement, Dragging, Resolving, Refilling, GameOver, Rescuing, Results
Events: OnRunStarted, OnPiecePicked, OnPiecePlaced, OnLinesCleared, OnTrayRefilled, OnGameOver, OnRescueOffered, OnRunEnded
```

**Aturan.**
- Input dikunci saat `Resolving`/`Refilling`.
- Drag yang dibatalkan mengembalikan piece ke tray.
- Game over dievaluasi setelah refill dan animasi selesai.
- `OnRunEnded` membawa payload: score, lines, combo max, streak max, duration, rescues, seed, placements.
- Jika app di-background saat run, simpan snapshot; restore saat kembali.

---

## 7. Services

### 7.1 Interface

```csharp
public interface ISaveService { SaveData Load(); void Save(SaveData data); void Delete(); }
public interface IAnalyticsService { void Log(string name, IReadOnlyDictionary<string, object> p = null); void SetConsent(bool granted); }
public interface IAdService { void Initialize(bool consent); bool IsInterstitialReady { get; } void ShowInterstitial(); void LoadRewarded(); void ShowRewarded(Action<bool> onReward); }
public interface IIapService { void Initialize(); void Purchase(string sku, Action<bool> onResult); void Restore(Action<bool> onResult); bool IsEntitled(string sku); }
public interface IRemoteConfigService { int GetInt(string key, int fallback); bool GetBool(string key, bool fallback); string GetString(string key, string fallback); }
public interface IConsentService { void Request(Action<bool> onResult); bool IsGranted { get; } }
public interface IClock { DateTime UtcNow { get; } DateTime LocalNow { get; } }
public interface ILeaderboardService {
    Task<SubmitResult> SubmitRunAsync(RunSubmission submission);
    Task<LeaderboardPage> GetLeaderboardAsync(LeaderboardQuery query);
    Task<SeasonState> GetSeasonAsync();
    Task SetDisplayNameAsync(string name);
    Task SetOptOutAsync(bool optOut);
    Task ReportPlayerAsync(string uid, string reason);
}
```

### 7.2 Failure behavior

| Service | Gagal | Perilaku |
|---|---|---|
| Save | File korup | Coba backup; jika gagal, mulai baru dengan notifikasi |
| Save | Disk penuh | Tampilkan error, jangan crash, pertahankan sesi |
| Analytics | Offline | Buffer maksimal 50 event, flush saat online |
| Ads | Gagal load | Lanjut tanpa iklan; jangan retry loop |
| Ads | Consent ditolak | Non-personalized atau tidak ada iklan |
| IAP | Pending | Tampilkan status pending; restore saat launch berikutnya |
| IAP | Network error | Tampilkan retry; jangan beri entitlement |
| Remote Config | Gagal | Pakai default yang aman |
| Consent | Gagal | Default non-personalized; core tetap jalan |
| Leaderboard | Offline | Antre submit; tampilkan cache + label "terakhir diperbarui" |
| Leaderboard | Submit ditolak | Tampilkan alasan generik; jangan hapus skor lokal |
| Leaderboard | Season berakhir | Tawarkan submit ke season berikutnya; jangan crash |
| Leaderboard | Server error | Fallback cache; retry dengan backoff |

---

## 8. Save System

**Lokasi:** `Application.persistentDataPath/save.json` + `save.bak`.

**Format:**
```json
{
  "version": 1,
  "player": { "level": 1, "xp": 0, "coins": 0, "bestScore": 0, "totalRuns": 0 },
  "settings": { "music": true, "sfx": true, "haptics": true, "reducedMotion": false, "colorblind": "off", "language": "id" },
  "entitlements": { "removeAds": false, "themes": ["classic"] },
  "daily": { "lastClaimDate": "2026-12-05", "streak": 3, "graceTokens": 1, "lastChallengeDate": "2026-12-05" },
  "stats": { "linesTotal": 0, "perfectClears": 0, "bestCombo": 0, "bestStreak": 0 },
  "leaderboard": { "displayName": "Player-4821", "optOut": false, "lastSeasonId": "2026-W49", "lastRank": 7, "tier": "gold" },
  "flags": { "ftueComplete": false, "starterPackSeen": false }
}
```

**Aturan.**
- Tulis atomik: temp file → flush → replace; simpan backup sebelum replace.
- Migrasi versi: `SaveMigrator.Migrate(json, fromVersion)`.
- Jangan menyimpan PII.
- Jangan menyimpan receipt mentah; simpan status entitlement.
- Reset harian memakai tanggal lokal, bukan UTC, untuk pengalaman pemain; leaderboard memakai UTC+7.
- Jika waktu mundur (clock tampering), jangan beri reward ganda; gunakan `lastClaimDate` dan validasi server jika tersedia.

---

## 9. Analytics

**Prinsip:** event kecil, konsisten, tanpa PII. Nama event `snake_case`.

| Event | Parameter utama | Kapan |
|---|---|---|
| `app_open` | `cold_start`, `version` | Boot |
| `session_start` | `session_id`, `source` | Sesi baru |
| `ftue_step` | `step`, `completed` | Onboarding |
| `run_start` | `mode`, `seed` | Run mulai |
| `piece_placed` | `piece_id`, `x`, `y`, `placements` | Setelah valid |
| `line_clear` | `lines`, `cells`, `combo`, `streak`, `score_gain` | Clear |
| `run_end` | `score`, `lines`, `duration`, `placements`, `rescues`, `cause` | Game over/quit |
| `rescue_offer` | `score`, `source` | Offer muncul |
| `rescue_accept` | `source` (ad/coin) | Rescue dipakai |
| `ad_request` | `format`, `placement` | Sebelum request |
| `ad_impression` | `format`, `placement`, `revenue` | Impresi |
| `ad_reward` | `placement`, `reward` | Reward granted |
| `iap_view` | `sku`, `placement` | Shop dibuka |
| `iap_purchase` | `sku`, `price`, `currency`, `result` | Hasil pembelian |
| `daily_start` | `date`, `seed` | Daily mulai |
| `daily_complete` | `score`, `date` | Daily selesai |
| `streak_update` | `streak`, `grace_used` | Streak berubah |
| `setting_change` | `key`, `value` | Settings |
| `leaderboard_view` | `tab`, `season_id`, `tier` | Tab dibuka |
| `leaderboard_submit` | `season_id`, `score`, `rank_bucket`, `result` | Submit selesai |
| `leaderboard_rank` | `season_id`, `rank_bucket`, `is_bot_visible` | Rank ditampilkan |
| `pacer_impression` | `mode`, `count_visible` | Pacer terlihat |
| `pacer_replaced` | `mode`, `reason` | Pacer diganti |
| `report_player` | `reason_category` | Report dikirim |
| `error` | `code`, `message`, `context` | Error non-fatal |

**Aturan.**
- `session_id` acak per sesi; `run_id` per run.
- Jangan kirim nama perangkat, email, atau ID iklan mentah ke analytics.
- `consent_state` disertakan di event yang relevan.
- Buffer offline maksimal 50 event; drop tertua jika penuh.

---

## 10. Remote Config

| Key | Default | Fungsi |
|---|---|---|
| `interstitial_cooldown_sec` | 180 | Jeda antar interstitial |
| `interstitial_session_cap` | 2 | Maks per sesi |
| `interstitial_daily_cap` | 6 | Maks per hari |
| `ftue_ad_free_runs` | 3 | Run bebas iklan |
| `rewarded_daily_cap` | 12 | Maks rewarded per hari |
| `rescue_coin_cost` | 250 | Harga rescue |
| `economy_multiplier` | 1.0 | Multiplier koin (hati-hati inflasi) |
| `feature_journey` | false | Flag mode Journey |
| `feature_season_pass` | false | Flag season pass |
| `banner_menu_enabled` | true | Banner di menu |
| `interstitial_enabled` | true | Kill switch |
| `min_supported_version` | "1.0.0" | Force update |
| `daily_seed_salt` | "kubosnap-v1" | Salt seed harian |
| `leaderboard_enabled` | true | Kill switch leaderboard |
| `pacer_mode` | `cold_start` | `cold_start` / `hybrid` / `off` |
| `pacer_max_ratio` | 0.8 | Maks rasio pacer per cohort |
| `pacer_min_real_players` | 45 | Ambang organic |
| `pacer_max_top3` | 1 | Maks pacer di top 3 |
| `pacer_max_top10` | 3 | Maks pacer di top 10 |
| `leaderboard_season_tz` | `Asia/Jakarta` | Timezone season |
| `leaderboard_cache_sec` | 30 | Cache leaderboard |

**Aturan.**
- Default harus aman (fitur baru off).
- Jangan memakai remote config untuk menaikkan kesulitan berdasarkan status pembayaran.
- Perubahan monetisasi harus lewat review etika.

---

## 11. Ads & IAP

### 11.1 Ads

- SDK: AdMob Unity plugin + UMP.
- Inisialisasi setelah consent; jika consent belum ada, jangan request personalized ads.
- Interstitial: preload setelah result; tampilkan hanya jika `CanShowInterstitial()`.
- Rewarded: load on demand; tampilkan; callback `onReward(true/false)`.
- Banner: hanya di Home/Shop/Settings; destroy saat masuk game.
- Test ads di development; pastikan tidak ada test ad di production.
- Frequency caps disimpan di save + remote config.
- Analytics untuk request/impression/reward/error.

### 11.2 IAP

- Unity IAP dengan Google Play Billing 7.
- Produk: `remove_ads`, `remove_ads_bundle`, `coins_500`, `coins_1500`, `coins_4000`, `theme_*`, `starter_pack`.
- Non-consumable: restore saat launch; entitlement lokal + server.
- Consumable: acknowledge setelah sukses; tambah koin lewat `RewardService` idempoten.
- Validasi receipt: Cloud Function → Google Play Developer API → simpan entitlement dengan purchase token sebagai idempotency key.
- Jangan memberi entitlement dari client callback tanpa validasi (kecuali mode offline dengan risiko yang diterima; dokumentasikan).
- Harga dari metadata billing; jangan hardcode.

### 11.3 Consent

- UMP meminta consent sebelum ad SDK init.
- Simpan status; sediakan "Ubah pilihan iklan" di Settings.
- Jika ditolak: non-personalized ads atau tidak ada ads; core tetap jalan.
- Untuk pengguna yang mungkin anak: non-personalized.

---

## 12. UI Architecture

- uGUI + TextMeshPro; Canvas Scaler 1080×1920, match 0.5.
- `ScreenManager` dengan stack: Home, Game, Result, Daily, Shop, Settings, Consent.
- Safe area handler untuk notch dan gesture bar.
- Animasi layar 200–250 ms; tidak memblokir input.
- Tombol minimal 48×48 dp; area sentuh lebih besar dari visual.
- Semua teks lewat localization table; tidak ada teks hardcoded di prefab.
- State kosong/error/loading untuk Shop, Daily, leaderboard.
- Reduced motion mematikan animasi non-esensial.

---

## 13. Performance Budget

| Area | Budget |
|---|---|
| Frame time | 16,6 ms (60fps) |
| Gameplay logic | ≤ 2 ms |
| UI | ≤ 3 ms |
| Rendering | ≤ 8 ms |
| Margin | ≥ 3 ms |
| Draw calls | ≤ 100 |
| Particles aktif | ≤ 120 |
| Alokasi per frame (gameplay) | 0 B |
| Cold start | ≤ 2,5 s |
| Scene load | ≤ 1 s |
| Memori | ≤ 200 MB |
| AAB | ≤ 60 MB |

**Teknik.**
- Object pooling untuk sel, particle, popup skor.
- Sprite atlas; texture compression ASTC.
- Hindari `GetComponent` di Update; cache referensi.
- Hindari LINQ di hot path.
- Canvas dipisah untuk elemen yang sering berubah (skor) dan statis.
- Profiling di device low-end (RAM 2–3 GB) setiap milestone.

---

## 14. Testing

### 14.1 EditMode (NUnit)
- Board: placement valid/invalid, bounds, overlap.
- Clear: satu baris, satu kolom, intersection (hitung sel sekali), multiple lines.
- Scoring: contoh GDD, streak reset, perfect clear, overflow.
- Generator: determinisme, tidak ada tray mustahil, duplicate rule, pity cap, daily seed.
- Save: serialisasi, migrasi, korupsi, backup.
- Rescue: dua baris paling penuh, guarantee placeable.

### 14.2 Property-based
- Random 10.000 sequence: board tidak pernah korup, sel di luar bounds tidak pernah terisi.
- Clear idempotent: clear dua kali tidak mengubah board.
- Score monotonik kecuali rescue (rescue tidak mengurangi skor).
- Replay: seed + placement log menghasilkan skor sama.

### 14.3 PlayMode
- Boot → Home → Play → Place → Game over → Result.
- Pause/resume; app background/foreground.
- Settings toggle; localization switch.
- Consent flow dengan fake consent.

### 14.4 Integration
- Ads dengan fake service: cap, skip conditions, reward callback.
- IAP dengan fake billing: success, pending, cancel, restore.
- Offline: core tetap jalan; analytics buffer; ads gagal.
- Leaderboard dengan fake backend: submit, rank, cache, season rollover, pacer label.

### 14.5 Device matrix
- Android 8, 10, 12, 14.
- RAM 2 GB, 4 GB, 8 GB.
- Layar 720×1280, 1080×2400, 1440×3200.
- Notch dan gesture navigation.

### 14.6 Leaderboard
- Comparator tie-breaker: skor, waktu, rescue, lines, hash.
- Promosi/degradasi di batas.
- Hadiah idempoten (finalize dua kali tidak menggandakan).
- Replay validation: run valid diterima, satu langkah ilegal ditolak.
- Season rollover: entry lama tidak bocor ke season baru.
- Pacer: selalu berlabel, maks 1 di top 3, maks 3 di top 10.
- Pacer off saat real players ≥ threshold.
- Opt-out: tidak muncul di list publik.
- Ban: hilang dari list; appeal tercatat.
- Offline submit: antre, retry, tidak duplikat.

---

## 15. CI/CD

- GitHub Actions + GameCI.
- PR: compile + EditMode tests + lint (jika ada).
- Tag `v*`: build AAB, upload artifact, manual internal testing.
- Cache `Library/` untuk mempercepat build.
- Signing key di CI secret; jangan commit.
- Version: `major.minor.patch` + build number otomatis.
- Build report disimpan sebagai artifact.

---

## 16. Security

- IL2CPP + managed code stripping.
- Tidak ada debug menu di release.
- Tidak ada secret di client; validasi receipt di server.
- Obfuscation opsional; jangan mengandalkan client-side anti-cheat.
- Leaderboard: hadiah besar hanya jika skor divalidasi server (replay) — jika belum, hadiah kecil dan terima risiko.
- Jangan log token/purchase detail.
- Privacy: consent state, data deletion, no PII.
- Dependency audit: cek lisensi dan kerentanan.

---

## 17. Leaderboard Backend

**Rekomendasi:** Firebase Auth (anonymous) + Firestore + Cloud Functions + App Check.

### Alur submit

```text
Client:
  run selesai → RunSubmission { seed, mode, placements[], score, lines, rescues }
  → callable submitRun (with App Check token)

Server (transaction):
  validate auth + app check + rate limit
  if season not active → reject SEASON_CLOSED
  if mode != classic → reject MODE_NOT_RANKED
  if score > theoreticalMax(placements) → reject INVALID_SCORE
  if entry exists && newScore <= oldScore → return unchanged
  write entry { score, lines, rescues, submittedAt: serverTimestamp, replayHash }
  if score in potential top 10 → enqueue replay validation
  return { accepted, rank, seasonId, tier }
```

### Replay validation

- Server memakai library C# core (atau port TypeScript yang diuji terhadap golden vectors) untuk menjalankan ulang `seed + placements`.
- Jika skor hasil != skor klien → flag + shadowban.
- Golden vectors disimpan di repo test; perubahan core harus lulus vektor ini.
- Replay divalidasi async untuk top 10; entry berstatus `pending` sampai lulus.
- Untuk MVP tanpa validator server, hadiah liga kecil dan skor top 10 ditandai "pending review".

### Endpoint

| Function | Input | Output | Rate limit |
|---|---|---|---|
| `submitRun` | submission | `{accepted, rank, seasonId, tier}` | 1/30s, 60/hari |
| `getLeaderboard` | `{tab, cursor}` | `{entries[], me, season, tier}` | 60/menit |
| `getSeason` | — | `{seasonId, endsAt, tier}` | 60/menit |
| `setDisplayName` | `{name}` | `{ok}` | 3/hari |
| `setOptOut` | `{optOut}` | `{ok}` | 5/hari |
| `reportPlayer` | `{uid, reason}` | `{ok}` | 10/hari |

### Index & query

```text
entries: (seasonId ASC, cohortId ASC, score DESC, submittedAt ASC)
daily:   (score DESC, submittedAt ASC)
```

- Cohort 50 → satu query, limit 50.
- Global daily → limit 100.
- `me` diambil terpisah dengan `where uid == currentUser`; tidak perlu scan seluruh list.
- Cache 30 detik; invalidasi saat submit finalize.

### Biaya

- Firestore reads: 50–100 per view. Dengan 10.000 DAU dan 25% view rate → ±250.000 read/hari; masih dalam kuota kecil.
- Gunakan cache klien 30–60 detik untuk mengurangi read.
- Jangan menyimpan replay lengkap di collection publik; simpan hash + replay di storage privat untuk audit.

---

## 18. Struktur Folder

```text
Assets/
  _Project/
    Core/
      Board/
      Pieces/
      Scoring/
      Generator/
      Run/
      Rng/
    Game/
      Controllers/
      Views/
      Input/
      Effects/
    UI/
      Screens/
      Components/
    Services/
      Save/
      Analytics/
      Ads/
      Iap/
      RemoteConfig/
      Consent/
      Audio/
      Haptics/
      Leaderboard/
      Leaderboard/Fake/
    Content/
      Pieces/
      Themes/
      Localization/
    Scenes/
    Tests/
      EditMode/
      PlayMode/
```

---

## 19. Risiko Teknis

| Risiko | Dampak | Mitigasi |
|---|---|---|
| Bitboard 64-bit tidak cocok untuk WebGL | Port web tertunda | Gunakan `byte[64]` jika target web |
| SDK ads menambah ukuran build | AAB > 60 MB | Mediasi bertahap; ukur ukuran |
| IAP validation server down | Pembelian tertunda | Antrekan, retry, beri entitlement sementara dengan audit |
| Determinisme RNG berubah antar versi | Daily replay beda | Kunci algoritma, golden test |
| Save korup | Progres hilang | Backup + migrasi + atomic write |
| Low-end frame drop | Pengalaman buruk | Pooling, particle cap, quality tiers |
| Timezone abuse | Daily ganda | Simpan tanggal, validasi server |
| Ad SDK consent mismatch | Pelanggaran privasi | UMP sebelum init; audit SDK |
| Leaderboard cheat | Hadiah tidak adil | Validasi replay atau hadiah kecil |
| Asset AI tidak berlisensi | Takedown | Provenance + review legal |
| Leaderboard cold start | Liga terasa kosong | Pacer berlabel + cohort adaptif |
| Pacer tidak sengaja tampil sebagai manusia | Kepercayaan hancur | Label hard-coded + UI test + audit |
| Display name toksik | Report tinggi | Filter, report, ban, anonim default |
| Season rollover race | Hadiah ganda/hilang | Transaksi + lock + idempoten |
| Firestore read cost | Biaya naik | Cache, limit, index, pagination |
| Replay validator drift | Skor valid ditolak | Golden vectors + versioning |

---

## 20. Release Checklist Teknis

- [ ] Build signed, versi benar.
- [ ] Test ads dimatikan.
- [ ] Tidak ada log debug di release.
- [ ] Consent flow diuji.
- [ ] Remove Ads diuji.
- [ ] Restore purchase diuji.
- [ ] Offline core diuji.
- [ ] Save migration diuji.
- [ ] Crash-free ≥ 99,5% di internal.
- [ ] Performance di low-end memenuhi budget.
- [ ] Analytics event terverifikasi.
- [ ] Privacy policy dan data safety cocok.
- [ ] Tidak ada secret di repo.
- [ ] Leaderboard submit/rank diuji di fake + staging.
- [ ] Pacer selalu berlabel; UI test menangkap label hilang.
- [ ] Replay validation lulus golden vectors.
- [ ] Season rollover idempoten.
- [ ] Opt-out, report, ban diuji.
- [ ] Kill switch leaderboard diuji.
