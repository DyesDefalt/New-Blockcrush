// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class AppLocalizationsId extends AppLocalizations {
  AppLocalizationsId([String locale = 'id']) : super(locale);

  @override
  String get appTitle => 'KuboSnap';

  @override
  String get appTagline => 'Puzzle blok 8x8 yang jernih';

  @override
  String get playClassic => 'Main Klasik';

  @override
  String get dailyChallenge => 'Tantangan Harian';

  @override
  String get practiceMode => 'Mode Latihan';

  @override
  String get league => 'Liga';

  @override
  String get shop => 'Toko';

  @override
  String get settings => 'Pengaturan';

  @override
  String get pause => 'Jeda';

  @override
  String get paused => 'Dijeda';

  @override
  String get resume => 'Lanjutkan';

  @override
  String get restart => 'Ulangi';

  @override
  String get quit => 'Keluar';

  @override
  String get home => 'Beranda';

  @override
  String get back => 'Kembali';

  @override
  String get cancel => 'Batal';

  @override
  String get confirm => 'Konfirmasi';

  @override
  String get retry => 'Coba Lagi';

  @override
  String get save => 'Simpan';

  @override
  String get close => 'Tutup';

  @override
  String get next => 'Lanjut';

  @override
  String get skip => 'Lewati';

  @override
  String get done => 'Selesai';

  @override
  String get claim => 'Klaim';

  @override
  String get claimed => 'Diklaim';

  @override
  String get owned => 'Dimiliki';

  @override
  String get equipped => 'Dipakai';

  @override
  String get equip => 'Pakai';

  @override
  String get free => 'Gratis';

  @override
  String get loading => 'Memuat...';

  @override
  String get missions => 'Misi';

  @override
  String get achievements => 'Pencapaian';

  @override
  String get scoreLabel => 'Skor';

  @override
  String get bestScoreLabel => 'Terbaik';

  @override
  String get bestScoreFull => 'Skor Terbaik';

  @override
  String comboBadge(int count) {
    return 'COMBO x$count';
  }

  @override
  String streakBadge(int count) {
    return 'STREAK $count';
  }

  @override
  String get perfectClear => 'BERSIH SEMPURNA!';

  @override
  String coinsCount(int count) {
    return '$count';
  }

  @override
  String coinsWithLabel(int count) {
    return '$count Koin';
  }

  @override
  String levelBadge(int level) {
    return 'Lv. $level';
  }

  @override
  String get linesClearedLabel => 'Baris';

  @override
  String xpGain(int xp) {
    return '+$xp XP';
  }

  @override
  String levelUpTitle(int level) {
    return 'Naik Level! Lv. $level';
  }

  @override
  String coinsEarned(int coins) {
    return '+$coins Koin';
  }

  @override
  String ftueStepLabel(int current, int total) {
    return 'Langkah $current dari $total';
  }

  @override
  String get ftueStep1Title => 'Seret & Letakkan';

  @override
  String get ftueStep1Body =>
      'Seret blok ke board. Isi satu baris atau kolom untuk meledakkannya.';

  @override
  String get ftueStep2Title => 'Coba Sendiri';

  @override
  String get ftueStep2Body => 'Coba susun 3 blok ini untuk menghapus baris!';

  @override
  String get ftueStep2Success => 'Mantap, baris terhapus!';

  @override
  String get ftueStep3Title => 'Combo & Streak';

  @override
  String get ftueStep3Body =>
      'Combo = beberapa baris sekaligus. Streak = clear berturut-turut!';

  @override
  String get ftueStartPlaying => 'Mulai Bermain';

  @override
  String get gameOverTitle => 'Permainan Selesai';

  @override
  String get newBestBadge => 'Rekor Baru!';

  @override
  String get rescueTitle => 'Selamatkan Run?';

  @override
  String get rescueSubtitle =>
      'Bersihkan 2 baris terpadat & pertahankan skormu';

  @override
  String get rescueWatchAd => 'Tonton Iklan (~30d)';

  @override
  String get rescueUseCoins => 'Gunakan 250 Koin';

  @override
  String rescueUseCoinsAmount(int coins) {
    return 'Gunakan $coins Koin';
  }

  @override
  String get rescueNoThanks => 'Tidak, Akhiri Run';

  @override
  String doubleCoinsButton(int coins) {
    return 'Gandakan Koin (+$coins)';
  }

  @override
  String doubleCoinsAdLabel(int coins) {
    return 'Tonton Iklan (~30d) untuk +$coins Koin';
  }

  @override
  String get playAgain => 'Main Lagi';

  @override
  String get finalScoreLabel => 'Skor Akhir';

  @override
  String linesClearedCount(int count) {
    return '$count baris dihapus';
  }

  @override
  String get maxComboLabel => 'Combo Maks';

  @override
  String get maxStreakLabel => 'Streak Maks';

  @override
  String get adUnavailable => 'Iklan belum tersedia saat ini.';

  @override
  String dailyGiftButton(int coins) {
    return 'Hadiah Harian (+$coins Koin)';
  }

  @override
  String dailyGiftRemaining(int remaining, int total) {
    return 'Sisa $remaining dari $total hari ini';
  }

  @override
  String get dailyChallengeTitle => 'Tantangan Harian';

  @override
  String get dailyChallengeSubtitle =>
      'Board yang sama untuk semua pemain hari ini.';

  @override
  String dailyResetsIn(String time) {
    return 'Reset dalam $time';
  }

  @override
  String get dailyScoredAttemptNotice =>
      '1 Percobaan Berperingkat per hari. Skor 1.000+ dapat 100 koin (+50 di top 50%).';

  @override
  String get dailyAlreadyCompleted => 'Sudah Selesai Hari Ini';

  @override
  String get dailyStartScored => 'Mulai Percobaan Berperingkat';

  @override
  String get dailyPracticeUnlimited => 'Latihan Tanpa Batas';

  @override
  String get dailyPracticeNotice =>
      'Mode latihan tidak dihitung ke peringkat hari ini.';

  @override
  String dailyStreakBadge(int days) {
    return '${days}h';
  }

  @override
  String dailyStreakLabel(int days) {
    return 'Streak Harian: $days hari';
  }

  @override
  String graceTokenBadge(int count) {
    return '$count Token Pengaman';
  }

  @override
  String get graceTokenInfo =>
      'Melindungi 1 hari yang terlewat setiap bulan. Gratis untuk semua, tidak dijual.';

  @override
  String get dailyLoginTitle => 'Login Harian';

  @override
  String dailyLoginDay(int day) {
    return 'Hari $day';
  }

  @override
  String dailyLoginClaim(int coins) {
    return 'Klaim +$coins Koin';
  }

  @override
  String dailyTopPercentile(int percent) {
    return 'Top $percent%';
  }

  @override
  String get dailyMissionsTitle => 'Misi Harian';

  @override
  String missionProgress(int current, int target) {
    return '$current / $target';
  }

  @override
  String missionClearLines(int target) {
    return 'Hapus $target baris';
  }

  @override
  String missionPlayRuns(int target) {
    return 'Mainkan $target run';
  }

  @override
  String missionReachCombo(int target) {
    return 'Capai combo x$target';
  }

  @override
  String missionScoreInRun(int target) {
    return 'Raih skor $target dalam satu run';
  }

  @override
  String missionReachStreak(int target) {
    return 'Capai streak $target berturut-turut';
  }

  @override
  String get achievementsTitle => 'Pencapaian';

  @override
  String get achLines100Title => 'Penyapu Baris';

  @override
  String get achLines100Desc => 'Hapus total 100 baris.';

  @override
  String get achCombo4Title => 'Kaskade Empat';

  @override
  String get achCombo4Desc => 'Hapus 4 baris atau lebih dalam satu penempatan.';

  @override
  String get achStreak10Title => 'Aliran Tanpa Putus';

  @override
  String get achStreak10Desc => 'Capai streak 10 penempatan berturut-turut.';

  @override
  String get achPerfectClearTitle => 'Papan Bersih';

  @override
  String get achPerfectClearDesc => 'Kosongkan seluruh sel di papan.';

  @override
  String get achScore10kTitle => 'Klub Sepuluh Ribu';

  @override
  String get achScore10kDesc => 'Raih skor 10.000 dalam satu run.';

  @override
  String get achScore25kTitle => 'Arsitek Ulung';

  @override
  String get achScore25kDesc => 'Raih skor 25.000 dalam satu run.';

  @override
  String get achDailyStreak7Title => 'Rutin Mingguan';

  @override
  String get achDailyStreak7Desc =>
      'Selesaikan Tantangan Harian 7 hari berturut-turut.';

  @override
  String get achRuns50Title => 'Pemain Tekun';

  @override
  String get achRuns50Desc => 'Selesaikan 50 run.';

  @override
  String get achAllThemesTitle => 'Kolektor Tema';

  @override
  String get achAllThemesDesc => 'Buka semua 4 tema papan.';

  @override
  String get achScore5kNoRescueTitle => 'Presisi Murni';

  @override
  String get achScore5kNoRescueDesc =>
      'Raih skor 5.000+ dalam satu run tanpa Rescue.';

  @override
  String get leagueWeeklyTab => 'Liga Mingguan';

  @override
  String get leagueDailyTab => 'Peringkat Harian';

  @override
  String get leagueFriendsTab => 'Teman';

  @override
  String get leagueViewButton => 'Lihat Liga';

  @override
  String get tierBronze => 'Bronze';

  @override
  String get tierSilver => 'Silver';

  @override
  String get tierGold => 'Gold';

  @override
  String get tierPlatinum => 'Platinum';

  @override
  String get tierDiamond => 'Diamond';

  @override
  String leagueRankSummary(int rank, int total) {
    return 'Peringkat #$rank / $total';
  }

  @override
  String get leagueYouLabel => 'Kamu';

  @override
  String get pacerBadgeLabel => 'Pacer';

  @override
  String get pacerDisclosureNote =>
      'Pacer adalah bot latihan berlabel yang ditambahkan saat cohort masih kecil. Pacer tidak pernah memenangkan hadiah dan akan digantikan saat pemain nyata bergabung.';

  @override
  String get leagueHowRankingWorks => 'Cara Peringkat Dihitung';

  @override
  String get leagueHowRankingBody =>
      'Liga Mingguan mengurutkan skor terbaik dari satu run Klasik di cohort hingga 50 pemain. Seri diputus berdasarkan waktu submit lebih awal, lebih sedikit rescue, dan lebih banyak baris dihapus. Top 10 naik tier; 10 terbawah turun tier (kecuali Bronze).';

  @override
  String get leaguePromotionZone => 'Zona Promosi (Top 10)';

  @override
  String get leagueSafeZone => 'Zona Aman';

  @override
  String get leagueDemotionZone => 'Zona Degradasi (10 Terbawah)';

  @override
  String get leagueOptOutTitle =>
      'Sembunyikan Saya dari Papan Peringkat Publik';

  @override
  String get leagueOptOutSubtitle =>
      'Kamu tetap bisa melihat klasemen, namun nama dan skormu tetap privat.';

  @override
  String get leagueEditDisplayName => 'Ubah Nama Tampilan';

  @override
  String get leagueDisplayNameHint => 'Maks. 14 karakter (huruf, angka, spasi)';

  @override
  String get leagueDisplayNameUpdated => 'Nama tampilan diperbarui.';

  @override
  String get nameErrorEmpty => 'Nama tampilan tidak boleh kosong.';

  @override
  String get nameErrorTooLong => 'Nama tampilan maksimal 14 karakter.';

  @override
  String get nameErrorUrlBlocked =>
      'Tautan dan domain tidak diizinkan pada nama tampilan.';

  @override
  String get nameErrorPhoneBlocked =>
      'Nomor telepon tidak diizinkan pada nama tampilan.';

  @override
  String get nameErrorInvalidChars =>
      'Gunakan hanya huruf, angka, spasi, tanda hubung, atau garis bawah.';

  @override
  String get nameErrorBlockedTerm =>
      'Nama tampilan tersebut tidak diizinkan. Silakan pilih nama lain.';

  @override
  String get leagueReportPlayer => 'Laporkan Pemain';

  @override
  String get leagueReportConfirm => 'Kirim Laporan';

  @override
  String get leagueReportSubmitted =>
      'Laporan terkirim. Terima kasih telah menjaga KuboSnap tetap adil.';

  @override
  String get reportReasonOffensiveName => 'Nama tidak pantas atau menyinggung';

  @override
  String get reportReasonSuspectedCheat => 'Dugaan skor tidak wajar';

  @override
  String get reportReasonImpersonation => 'Peniruan identitas atau spam';

  @override
  String get leagueBlockPlayer => 'Blokir Pemain';

  @override
  String leagueBlockConfirm(String name) {
    return 'Sembunyikan $name dari tampilan papan peringkatmu?';
  }

  @override
  String leaguePlayerBlocked(String name) {
    return '$name telah disembunyikan dari tampilanmu.';
  }

  @override
  String get leagueEmptyNoRuns =>
      'Mainkan 1 run Klasik untuk masuk liga minggu ini.';

  @override
  String get leagueEmptyCohortFilling => 'Liga sedang diisi. Coba lagi nanti.';

  @override
  String get leagueLoading => 'Memuat papan peringkat...';

  @override
  String get leagueErrorLoad =>
      'Gagal memuat papan peringkat. Silakan coba lagi.';

  @override
  String leagueOfflineLastUpdated(String time) {
    return 'Terakhir diperbarui: $time';
  }

  @override
  String get leagueSeasonEnded =>
      'Season baru dimulai. Lihat hasil minggu lalu.';

  @override
  String get leagueMaintenanceNotice =>
      'Liga sedang istirahat untuk pemeliharaan. Permainan inti tetap berjalan normal.';

  @override
  String get leagueFriendsEmptyNotice =>
      'Papan peringkat Teman bersifat opsional dan segera hadir. Tidak ada teman palsu yang pernah ditampilkan.';

  @override
  String get leagueReplayPending => 'Memverifikasi';

  @override
  String leagueEntryRowSemantics(
    int rank,
    int total,
    String name,
    String score,
  ) {
    return 'Peringkat $rank dari $total, $name, $score poin';
  }

  @override
  String get shopTitle => 'Toko';

  @override
  String get shopSectionFeatured => 'Unggulan';

  @override
  String get shopSectionCoins => 'Paket Koin';

  @override
  String get shopSectionThemes => 'Tema Papan';

  @override
  String get shopRemoveAdsTitle => 'Hilangkan Iklan';

  @override
  String get shopRemoveAdsSubtitle =>
      'Hilangkan iklan paksa (interstitial & banner). Iklan berhadiah tetap opsional.';

  @override
  String get skuRemoveAdsTitle => 'Hilangkan Iklan';

  @override
  String get skuRemoveAdsDesc =>
      'Hilangkan iklan paksa (interstitial & banner). Iklan berhadiah tetap opsional.';

  @override
  String get skuRemoveAdsBundleTitle => 'Bundel Hilangkan Iklan';

  @override
  String get skuRemoveAdsBundleDesc =>
      'Hilangkan iklan paksa + 1.000 Koin + Tema Sunset.';

  @override
  String get skuCoins500Title => '500 Koin';

  @override
  String get skuCoins500Desc =>
      'Kantong koin awal untuk tema kosmetik dan rescue.';

  @override
  String get skuCoins1500Title => '1.650 Koin (+10%)';

  @override
  String get skuCoins1500Desc => '1.500 Koin ditambah 150 koin bonus.';

  @override
  String get skuCoins4000Title => '5.000 Koin (+25%)';

  @override
  String get skuCoins4000Desc => '4.000 Koin ditambah 1.000 koin bonus.';

  @override
  String get skuThemeSunsetTitle => 'Tema Sunset';

  @override
  String get skuThemeSunsetDesc =>
      'Palet papan senja hangat. Juga bisa dibuka dengan 2.500 Koin.';

  @override
  String get skuThemeNeonTitle => 'Tema Neon';

  @override
  String get skuThemeNeonDesc =>
      'Palet gelap berkilau yang tajam. Juga bisa dibuka dengan 2.500 Koin.';

  @override
  String get skuThemeBundleTitle => 'Bundel Tema';

  @override
  String get skuThemeBundleDesc =>
      'Membuka tema kosmetik Sunset dan Neon sekaligus.';

  @override
  String get skuStarterPackTitle => 'Paket Pemula';

  @override
  String get skuStarterPackDesc => 'Paket sekali beli: 800 Koin + Tema Sunset.';

  @override
  String get themeClassicTitle => 'Klasik';

  @override
  String get themeMonochromeTitle => 'Monokrom';

  @override
  String get themeSunsetTitle => 'Sunset';

  @override
  String get themeNeonTitle => 'Neon';

  @override
  String get shopFreeAccessibilityThemesNote =>
      'Tema Klasik dan Monokrom selalu gratis untuk semua pemain.';

  @override
  String shopUnlockWithCoins(int coins) {
    return 'Buka ($coins Koin)';
  }

  @override
  String get shopConfirmPurchaseTitle => 'Konfirmasi Pembelian';

  @override
  String shopConfirmPurchaseBody(String item, String price) {
    return 'Beli $item seharga $price?';
  }

  @override
  String get shopPendingPurchaseNotice =>
      'Pembelian menunggu konfirmasi. Item akan terbuka otomatis setelah Google Play mengonfirmasi pembayaran.';

  @override
  String get shopRestorePurchases => 'Pulihkan Pembelian';

  @override
  String get shopRestoreSuccess => 'Pembelian dipulihkan.';

  @override
  String get shopInsufficientCoins =>
      'Koin tidak cukup. Kumpulkan lagi dari run, tantangan harian, dan misi.';

  @override
  String shopPurchaseSuccess(String item) {
    return '$item berhasil dibuka!';
  }

  @override
  String get shopPurchaseFailed =>
      'Pembelian tidak dapat diselesaikan. Tidak ada biaya yang dikenakan.';

  @override
  String get settingsTitle => 'Pengaturan';

  @override
  String get settingsSectionAudio => 'Audio & Getaran';

  @override
  String get settingsSectionAccessibility => 'Aksesibilitas';

  @override
  String get settingsSectionAds => 'Preferensi Iklan';

  @override
  String get settingsSectionLanguage => 'Bahasa';

  @override
  String get settingsSectionPrivacy => 'Privasi & Legal';

  @override
  String get settingMusic => 'Musik';

  @override
  String get settingSfx => 'Efek Suara';

  @override
  String get settingHaptics => 'Getaran';

  @override
  String get settingReducedMotion => 'Kurangi Gerakan';

  @override
  String get settingReducedMotionDesc =>
      'Menonaktifkan guncangan layar, partikel ledakan, dan efek gerak lambat.';

  @override
  String get settingColorblindMode => 'Mode Buta Warna';

  @override
  String get colorblindOff => 'Mati';

  @override
  String get colorblindSymbols => 'Simbol';

  @override
  String get colorblindHighContrast => 'Kontras Tinggi';

  @override
  String get settingDisableRewardedAds =>
      'Nonaktifkan Iklan Berhadiah Opsional';

  @override
  String get settingDisableRewardedAdsDesc =>
      'Tersedia setelah membeli Hilangkan Iklan. Menyembunyikan tombol iklan berhadiah opsional.';

  @override
  String get settingLanguage => 'Bahasa';

  @override
  String get languageIndonesian => 'Bahasa Indonesia';

  @override
  String get languageEnglish => 'English';

  @override
  String get quickA11yTitle => 'Aksesibilitas Cepat';

  @override
  String get quickA11yButtonLabel => 'Opsi aksesibilitas';

  @override
  String get settingManageAdConsent => 'Kelola Persetujuan Iklan';

  @override
  String get settingPrivacyPolicy => 'Kebijakan Privasi';

  @override
  String get settingTermsOfService => 'Ketentuan Layanan';

  @override
  String get settingDeleteMyData => 'Hapus Data Saya';

  @override
  String get deleteDataConfirmTitle => 'Hapus Data Anda?';

  @override
  String get deleteDataConfirmBody =>
      'Tindakan ini menghapus progres lokal dan mengajukan penghapusan profil papan peringkat anonim Anda. Tindakan ini tidak dapat dibatalkan.';

  @override
  String get deleteDataConfirmButton => 'Hapus Permanen';

  @override
  String get deleteDataSuccess =>
      'Permintaan penghapusan data Anda telah diproses.';

  @override
  String get consentTitle => 'Pilihan Privasi Anda';

  @override
  String get consentBody =>
      'KuboSnap menggunakan iklan opsional agar tetap gratis. Pilih iklan personal atau non-personal di bawah. Anda dapat mengubahnya kapan saja di Pengaturan.';

  @override
  String get consentAcceptPersonalized => 'Izinkan Iklan Personal';

  @override
  String get consentUseNonPersonalized => 'Gunakan Iklan Non-Personal';

  @override
  String semanticsBoardSummary(int emptyCount, int occupiedCount, int fullest) {
    return '$emptyCount sel kosong, $occupiedCount terisi, baris terpadat memiliki $fullest blok';
  }

  @override
  String semanticsTrayPiece(int slot, String shapeName, int cells) {
    return 'Slot tray $slot: blok $shapeName, $cells sel';
  }

  @override
  String semanticsTraySlotEmpty(int slot) {
    return 'Slot tray $slot: kosong';
  }

  @override
  String semanticsScoreSummary(int score, int best) {
    return 'Skor $score, terbaik $best';
  }
}
