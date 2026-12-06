// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'KuboSnap';

  @override
  String get appTagline => 'Crisp 8x8 block puzzle';

  @override
  String get playClassic => 'Play Classic';

  @override
  String get dailyChallenge => 'Daily Challenge';

  @override
  String get practiceMode => 'Practice Mode';

  @override
  String get league => 'League';

  @override
  String get shop => 'Shop';

  @override
  String get settings => 'Settings';

  @override
  String get pause => 'Pause';

  @override
  String get paused => 'Paused';

  @override
  String get resume => 'Resume';

  @override
  String get restart => 'Restart';

  @override
  String get quit => 'Quit';

  @override
  String get home => 'Home';

  @override
  String get back => 'Back';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get retry => 'Retry';

  @override
  String get save => 'Save';

  @override
  String get close => 'Close';

  @override
  String get next => 'Next';

  @override
  String get skip => 'Skip';

  @override
  String get done => 'Done';

  @override
  String get claim => 'Claim';

  @override
  String get claimed => 'Claimed';

  @override
  String get owned => 'Owned';

  @override
  String get equipped => 'Equipped';

  @override
  String get equip => 'Equip';

  @override
  String get free => 'Free';

  @override
  String get loading => 'Loading...';

  @override
  String get missions => 'Missions';

  @override
  String get achievements => 'Achievements';

  @override
  String get scoreLabel => 'Score';

  @override
  String get bestScoreLabel => 'Best';

  @override
  String get bestScoreFull => 'Best Score';

  @override
  String comboBadge(int count) {
    return 'COMBO x$count';
  }

  @override
  String streakBadge(int count) {
    return 'STREAK $count';
  }

  @override
  String get perfectClear => 'PERFECT CLEAR!';

  @override
  String coinsCount(int count) {
    return '$count';
  }

  @override
  String coinsWithLabel(int count) {
    return '$count Coins';
  }

  @override
  String levelBadge(int level) {
    return 'Lv. $level';
  }

  @override
  String get linesClearedLabel => 'Lines';

  @override
  String xpGain(int xp) {
    return '+$xp XP';
  }

  @override
  String levelUpTitle(int level) {
    return 'Level Up! Lv. $level';
  }

  @override
  String coinsEarned(int coins) {
    return '+$coins Coins';
  }

  @override
  String ftueStepLabel(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get ftueStep1Title => 'Drag & Place';

  @override
  String get ftueStep1Body =>
      'Drag blocks onto the board. Fill a row or column to clear it.';

  @override
  String get ftueStep2Title => 'Try It Yourself';

  @override
  String get ftueStep2Body => 'Try placing these 3 blocks to clear a line!';

  @override
  String get ftueStep2Success => 'Great clear!';

  @override
  String get ftueStep3Title => 'Combos & Streaks';

  @override
  String get ftueStep3Body =>
      'Combo = multiple lines at once. Streak = consecutive clears!';

  @override
  String get ftueStartPlaying => 'Start Playing';

  @override
  String get gameOverTitle => 'Game Over';

  @override
  String get newBestBadge => 'New Best!';

  @override
  String get rescueTitle => 'Rescue Your Run?';

  @override
  String get rescueSubtitle => 'Clear 2 fullest rows & keep your score';

  @override
  String get rescueWatchAd => 'Watch Ad (~30s)';

  @override
  String get rescueUseCoins => 'Use 250 Coins';

  @override
  String rescueUseCoinsAmount(int coins) {
    return 'Use $coins Coins';
  }

  @override
  String get rescueNoThanks => 'No Thanks / Finish Run';

  @override
  String doubleCoinsButton(int coins) {
    return 'Double Coins (+$coins)';
  }

  @override
  String doubleCoinsAdLabel(int coins) {
    return 'Watch Ad (~30s) for +$coins Coins';
  }

  @override
  String get playAgain => 'Play Again';

  @override
  String get finalScoreLabel => 'Final Score';

  @override
  String linesClearedCount(int count) {
    return '$count lines cleared';
  }

  @override
  String get maxComboLabel => 'Max Combo';

  @override
  String get maxStreakLabel => 'Max Streak';

  @override
  String get adUnavailable => 'Ad not available right now.';

  @override
  String dailyGiftButton(int coins) {
    return 'Daily Gift (+$coins Coins)';
  }

  @override
  String dailyGiftRemaining(int remaining, int total) {
    return '$remaining of $total left today';
  }

  @override
  String get dailyChallengeTitle => 'Daily Challenge';

  @override
  String get dailyChallengeSubtitle => 'Same board for every player today.';

  @override
  String dailyResetsIn(String time) {
    return 'Resets in $time';
  }

  @override
  String get dailyScoredAttemptNotice =>
      '1 Scored Attempt per day. Score 1,000+ to earn 100 coins (+50 in top 50%).';

  @override
  String get dailyAlreadyCompleted => 'Already Completed Today';

  @override
  String get dailyStartScored => 'Start Scored Attempt';

  @override
  String get dailyPracticeUnlimited => 'Practice Unlimited';

  @override
  String get dailyPracticeNotice =>
      'Practice runs do not count toward today\'s rank.';

  @override
  String dailyStreakBadge(int days) {
    return '${days}d';
  }

  @override
  String dailyStreakLabel(int days) {
    return 'Daily Streak: $days days';
  }

  @override
  String graceTokenBadge(int count) {
    return '$count Grace Token';
  }

  @override
  String get graceTokenInfo =>
      'Protects 1 missed day each month. Free for everyone, never sold.';

  @override
  String get dailyLoginTitle => 'Daily Login';

  @override
  String dailyLoginDay(int day) {
    return 'Day $day';
  }

  @override
  String dailyLoginClaim(int coins) {
    return 'Claim +$coins Coins';
  }

  @override
  String dailyTopPercentile(int percent) {
    return 'Top $percent%';
  }

  @override
  String get dailyMissionsTitle => 'Daily Missions';

  @override
  String missionProgress(int current, int target) {
    return '$current / $target';
  }

  @override
  String missionClearLines(int target) {
    return 'Clear $target lines';
  }

  @override
  String missionPlayRuns(int target) {
    return 'Play $target runs';
  }

  @override
  String missionReachCombo(int target) {
    return 'Reach a x$target combo';
  }

  @override
  String missionScoreInRun(int target) {
    return 'Score $target in a single run';
  }

  @override
  String missionReachStreak(int target) {
    return 'Reach a $target-clear streak';
  }

  @override
  String get achievementsTitle => 'Achievements';

  @override
  String get achLines100Title => 'Line Sweeper';

  @override
  String get achLines100Desc => 'Clear 100 total lines.';

  @override
  String get achCombo4Title => 'Quad Cascade';

  @override
  String get achCombo4Desc => 'Clear 4 or more lines in a single placement.';

  @override
  String get achStreak10Title => 'Unbroken Flow';

  @override
  String get achStreak10Desc => 'Reach a 10-placement clear streak.';

  @override
  String get achPerfectClearTitle => 'Clean Slate';

  @override
  String get achPerfectClearDesc => 'Clear every cell on the board.';

  @override
  String get achScore10kTitle => 'Ten Thousand Club';

  @override
  String get achScore10kDesc => 'Reach a score of 10,000 in a single run.';

  @override
  String get achScore25kTitle => 'Master Architect';

  @override
  String get achScore25kDesc => 'Reach a score of 25,000 in a single run.';

  @override
  String get achDailyStreak7Title => 'Weekly Regular';

  @override
  String get achDailyStreak7Desc =>
      'Complete the Daily Challenge 7 days in a row.';

  @override
  String get achRuns50Title => 'Dedicated Puzzler';

  @override
  String get achRuns50Desc => 'Complete 50 runs.';

  @override
  String get achAllThemesTitle => 'Style Collector';

  @override
  String get achAllThemesDesc => 'Unlock all 4 board themes.';

  @override
  String get achScore5kNoRescueTitle => 'Pure Precision';

  @override
  String get achScore5kNoRescueDesc =>
      'Score 5,000+ in a single run without using Rescue.';

  @override
  String get leagueWeeklyTab => 'Weekly League';

  @override
  String get leagueDailyTab => 'Daily Rank';

  @override
  String get leagueFriendsTab => 'Friends';

  @override
  String get leagueViewButton => 'View League';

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
    return 'Rank #$rank / $total';
  }

  @override
  String get leagueYouLabel => 'You';

  @override
  String get pacerBadgeLabel => 'Pacer';

  @override
  String get pacerDisclosureNote =>
      'Pacers are labeled practice bots added when cohorts are small. They never win rewards and are replaced as real players join.';

  @override
  String get leagueHowRankingWorks => 'How Ranking Works';

  @override
  String get leagueHowRankingBody =>
      'Weekly League ranks your best single Classic run in a cohort of up to 50 players. Ties are broken by earliest submission, fewer rescues, and more lines cleared. Top 10 promote; bottom 10 demote (except Bronze).';

  @override
  String get leaguePromotionZone => 'Promotion Zone (Top 10)';

  @override
  String get leagueSafeZone => 'Safe Zone';

  @override
  String get leagueDemotionZone => 'Demotion Zone (Bottom 10)';

  @override
  String get leagueOptOutTitle => 'Hide Me from Public Leaderboards';

  @override
  String get leagueOptOutSubtitle =>
      'You can still view standings, but your name and score stay private.';

  @override
  String get leagueEditDisplayName => 'Edit Display Name';

  @override
  String get leagueDisplayNameHint =>
      'Up to 14 characters (letters, numbers, spaces)';

  @override
  String get leagueDisplayNameUpdated => 'Display name updated.';

  @override
  String get nameErrorEmpty => 'Display name cannot be empty.';

  @override
  String get nameErrorTooLong => 'Display name must be 14 characters or fewer.';

  @override
  String get nameErrorUrlBlocked =>
      'Links and domains are not allowed in display names.';

  @override
  String get nameErrorPhoneBlocked =>
      'Phone numbers are not allowed in display names.';

  @override
  String get nameErrorInvalidChars =>
      'Use only letters, numbers, spaces, hyphens, or underscores.';

  @override
  String get nameErrorBlockedTerm =>
      'That display name is not allowed. Please choose another.';

  @override
  String get leagueReportPlayer => 'Report Player';

  @override
  String get leagueReportConfirm => 'Submit Report';

  @override
  String get leagueReportSubmitted =>
      'Report submitted. Thank you for helping keep KuboSnap fair.';

  @override
  String get reportReasonOffensiveName => 'Offensive or inappropriate name';

  @override
  String get reportReasonSuspectedCheat => 'Suspected unfair score';

  @override
  String get reportReasonImpersonation => 'Impersonation or spam';

  @override
  String get leagueBlockPlayer => 'Block Player';

  @override
  String leagueBlockConfirm(String name) {
    return 'Hide $name from your leaderboard view?';
  }

  @override
  String leaguePlayerBlocked(String name) {
    return '$name has been hidden from your view.';
  }

  @override
  String get leagueEmptyNoRuns =>
      'Play 1 Classic run to enter this week\'s league.';

  @override
  String get leagueEmptyCohortFilling =>
      'League cohort is filling up. Check back soon.';

  @override
  String get leagueLoading => 'Loading leaderboard...';

  @override
  String get leagueErrorLoad => 'Could not load leaderboard. Please try again.';

  @override
  String leagueOfflineLastUpdated(String time) {
    return 'Last updated: $time';
  }

  @override
  String get leagueSeasonEnded =>
      'A new season has started. View last week\'s results.';

  @override
  String get leagueMaintenanceNotice =>
      'League is temporarily unavailable for maintenance. Core gameplay continues normally.';

  @override
  String get leagueFriendsEmptyNotice =>
      'Friends leaderboard is opt-in and coming soon. No fake friends are ever shown.';

  @override
  String get leagueReplayPending => 'Verifying';

  @override
  String leagueEntryRowSemantics(
    int rank,
    int total,
    String name,
    String score,
  ) {
    return 'Rank $rank of $total, $name, $score points';
  }

  @override
  String get shopTitle => 'Shop';

  @override
  String get shopSectionFeatured => 'Featured';

  @override
  String get shopSectionCoins => 'Coin Packs';

  @override
  String get shopSectionThemes => 'Board Themes';

  @override
  String get shopRemoveAdsTitle => 'Remove Ads';

  @override
  String get shopRemoveAdsSubtitle =>
      'Removes forced interstitial and banner ads. Rewarded ads remain optional.';

  @override
  String get skuRemoveAdsTitle => 'Remove Ads';

  @override
  String get skuRemoveAdsDesc =>
      'Removes forced interstitial and banner ads. Rewarded ads remain optional.';

  @override
  String get skuRemoveAdsBundleTitle => 'Remove Ads Bundle';

  @override
  String get skuRemoveAdsBundleDesc =>
      'Remove forced ads + 1,000 Coins + Sunset Theme (grants Neon Theme if Sunset is already owned).';

  @override
  String get skuCoins500Title => '500 Coins';

  @override
  String get skuCoins500Desc =>
      'Starter coin pouch for cosmetic themes and rescues.';

  @override
  String get skuCoins1500Title => '1,650 Coins (+10%)';

  @override
  String get skuCoins1500Desc => '1,500 Coins plus 150 bonus coins.';

  @override
  String get skuCoins4000Title => '5,000 Coins (+25%)';

  @override
  String get skuCoins4000Desc => '4,000 Coins plus 1,000 bonus coins.';

  @override
  String get skuThemeSunsetTitle => 'Sunset Theme';

  @override
  String get skuThemeSunsetDesc =>
      'Warm twilight board palette. Also unlockable for 2,500 Coins.';

  @override
  String get skuThemeNeonTitle => 'Neon Theme';

  @override
  String get skuThemeNeonDesc =>
      'Crisp luminous dark-slate palette. Also unlockable for 2,500 Coins.';

  @override
  String get skuThemeBundleTitle => 'Theme Bundle';

  @override
  String get skuThemeBundleDesc =>
      'Unlocks both Sunset and Neon cosmetic themes.';

  @override
  String get skuStarterPackTitle => 'Starter Pack';

  @override
  String get skuStarterPackDesc => 'One-time pack: 800 Coins + Sunset Theme.';

  @override
  String get themeClassicTitle => 'Classic';

  @override
  String get themeMonochromeTitle => 'Monochrome';

  @override
  String get themeSunsetTitle => 'Sunset';

  @override
  String get themeNeonTitle => 'Neon';

  @override
  String get shopFreeAccessibilityThemesNote =>
      'Classic and Monochrome themes are always free for every player.';

  @override
  String shopUnlockWithCoins(int coins) {
    return 'Unlock ($coins Coins)';
  }

  @override
  String get shopConfirmPurchaseTitle => 'Confirm Purchase';

  @override
  String shopConfirmPurchaseBody(String item, String price) {
    return 'Buy $item for $price?';
  }

  @override
  String get shopPendingPurchaseNotice =>
      'Purchase is pending confirmation. Items unlock automatically once Google Play confirms payment.';

  @override
  String get shopRestorePurchases => 'Restore Purchases';

  @override
  String get shopRestoreSuccess => 'Purchases restored.';

  @override
  String get shopInsufficientCoins =>
      'Insufficient coins. Earn more from runs, daily challenges, and missions.';

  @override
  String shopPurchaseSuccess(String item) {
    return 'Unlocked $item!';
  }

  @override
  String get shopPurchaseFailed =>
      'Purchase could not be completed. No charge was applied.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionAudio => 'Audio & Haptics';

  @override
  String get settingsSectionAccessibility => 'Accessibility';

  @override
  String get settingsSectionAds => 'Ad Preferences';

  @override
  String get settingsSectionLanguage => 'Language';

  @override
  String get settingsSectionPrivacy => 'Privacy & Legal';

  @override
  String get settingMusic => 'Music';

  @override
  String get settingSfx => 'Sound Effects';

  @override
  String get settingHaptics => 'Haptics';

  @override
  String get settingReducedMotion => 'Reduced Motion';

  @override
  String get settingReducedMotionDesc =>
      'Disables screen shake, burst particles, and slow-motion effects.';

  @override
  String get settingColorblindMode => 'Colorblind Mode';

  @override
  String get colorblindOff => 'Off';

  @override
  String get colorblindSymbols => 'Symbols';

  @override
  String get colorblindHighContrast => 'High Contrast';

  @override
  String get settingDisableRewardedAds => 'Disable Optional Rewarded Ads';

  @override
  String get settingDisableRewardedAdsDesc =>
      'Available after purchasing Remove Ads. Hides optional rewarded ad buttons.';

  @override
  String get settingLanguage => 'Language';

  @override
  String get languageIndonesian => 'Bahasa Indonesia';

  @override
  String get languageEnglish => 'English';

  @override
  String get quickA11yTitle => 'Quick Accessibility';

  @override
  String get quickA11yButtonLabel => 'Accessibility options';

  @override
  String get settingManageAdConsent => 'Manage Ad Consent';

  @override
  String get settingPrivacyPolicy => 'Privacy Policy';

  @override
  String get settingTermsOfService => 'Terms of Service';

  @override
  String get settingDeleteMyData => 'Delete My Data';

  @override
  String get deleteDataConfirmTitle => 'Delete Your Data?';

  @override
  String get deleteDataConfirmBody =>
      'This deletes your local save and requests removal of your anonymous leaderboard profile. This action cannot be undone.';

  @override
  String get deleteDataConfirmButton => 'Delete Permanently';

  @override
  String get deleteDataSuccess =>
      'Your data deletion request has been processed.';

  @override
  String get consentTitle => 'Your Privacy Choices';

  @override
  String get consentBody =>
      'KuboSnap uses optional ads to stay free. Choose personalized or non-personalized ads below. You can change this anytime in Settings.';

  @override
  String get consentAcceptPersonalized => 'Allow Personalized Ads';

  @override
  String get consentUseNonPersonalized => 'Use Non-Personalized Ads';

  @override
  String semanticsBoardSummary(int emptyCount, int occupiedCount, int fullest) {
    return '$emptyCount empty cells, $occupiedCount filled, fullest row has $fullest blocks';
  }

  @override
  String semanticsTrayPiece(int slot, String shapeName, int cells) {
    return 'Tray slot $slot: $shapeName block, $cells cells';
  }

  @override
  String semanticsTraySlotEmpty(int slot) {
    return 'Tray slot $slot: empty';
  }

  @override
  String semanticsScoreSummary(int score, int best) {
    return 'Score $score, best $best';
  }

  @override
  String get ageGateTitle => 'Confirm Your Birth Year';

  @override
  String get ageGateBody =>
      'Enter your birth year so KuboSnap can apply the right privacy, advertising, and leaderboard protections for your age.';

  @override
  String get ageGatePromptYear => 'Birth Year';

  @override
  String get ageGateConfirm => 'Continue';

  @override
  String get ageGateChildNotice =>
      'Players under 13 use Child-Safe Mode: personalized ads, behavioral analytics, public leaderboards, and custom display names are turned off automatically.';

  @override
  String get ageGateSelectYear => 'Select your birth year';

  @override
  String get ageGateUnder13Badge => 'Under 13 · Child-Safe Mode';

  @override
  String get privacyPolicySummaryBody =>
      'KuboSnap collects the minimum data needed to run fairly and safely.\n\n• Anonymous Account: We use an anonymous Firebase Auth ID to sync scores and prevent cheating — no email, phone number, or real name is required.\n• Local Save & Preferences: Game progress, themes, and accessibility settings are stored locally on your device.\n• Ads & Consent: Ads load only after your consent choice (GDPR / UU PDP). Players under 13 receive only non-personalized G-rated ads, with behavioral analytics and public leaderboards disabled.\n• Analytics: Telemetry is scrubbed of personal identifiers and requires consent (and age 13+).\n• Your Rights & Deletion: You can update ad preferences or permanently delete your server profile, leaderboard entries, and anonymous ID anytime in Settings → Delete My Data.';

  @override
  String get termsOfServiceSummaryBody =>
      'By playing KuboSnap, you agree to these core terms:\n\n• Fair Play: Ranked Classic and Daily Challenge runs include deterministic replay verification. Forged scores, tampering, or abusive display names may result in score rejection or leaderboard restriction.\n• Pacer Transparency: When league cohorts are small, clearly labeled \"Pacer\" benchmark entries may fill empty slots. Pacers never claim human coin rewards.\n• In-App Purchases: All purchases are processed securely by Google Play Billing and verified server-side. Remove Ads removes forced interstitial and banner ads; rewarded ads remain optional. Refunds follow Google Play policies.\n• Age & Safety: Players under 13 play in Child-Safe Mode without public leaderboards or personalized ads.\n• Support & Appeals: Contact support with your anonymous Support ID found in Settings → About.';

  @override
  String get privacyPolicyUrlLabel => 'https://kubosnap.app/privacy';

  @override
  String get termsOfServiceUrlLabel => 'https://kubosnap.app/terms';

  @override
  String get settingsLicensesTitle => 'Open Source Licenses';

  @override
  String get settingsLicensesSubtitle =>
      'View third-party package licenses and notices.';

  @override
  String get settingsAboutTitle => 'About & Support ID';

  @override
  String get settingsSupportIdLabel => 'Anonymous Support ID';

  @override
  String get settingsCopyId => 'Copy ID';

  @override
  String get settingsDeleteFailed =>
      'Could not reach the server to delete your online data. Please connect to the internet and try again.';

  @override
  String get leagueMaintenanceTitle => 'League Under Maintenance';

  @override
  String get leagueMaintenanceBody =>
      'Online leaderboards are temporarily paused for maintenance. Your Classic and Daily gameplay continue normally.';

  @override
  String get leagueMinorBlockedTitle => 'Public Leaderboards Disabled';

  @override
  String get leagueMinorBlockedBody =>
      'To protect players under 13, public leaderboards and custom display names are turned off in Child-Safe Mode. Enjoy Classic and Daily Challenge offline anytime!';

  @override
  String get leagueReportFailed =>
      'Could not submit report right now. Please check your connection and try again.';

  @override
  String get leagueReportSuccess =>
      'Report submitted. Thank you for helping keep KuboSnap fair.';

  @override
  String get leagueBadgePromotion => 'Promote';

  @override
  String get leagueBadgeSafe => 'Safe';

  @override
  String get leagueBadgeDemotion => 'Demote';

  @override
  String get shopRestoreNoneFound =>
      'No previous non-consumable purchases were found for this account.';

  @override
  String shopRestoreCount(int count) {
    return 'Restored $count purchase(s).';
  }

  @override
  String get a11yPiecePlaced => 'Placed';

  @override
  String get a11yPieceStatusPlaceable => 'placeable';

  @override
  String get a11yPieceStatusBlocked => 'blocked';

  @override
  String a11yPieceSummary(String name, int cells, String status) {
    return '$name, $cells cells, $status';
  }

  @override
  String a11yBoardSummary(int filled, int row, int available) {
    return '$filled of 64 cells filled, row $row is fullest, $available of 3 tray pieces placeable';
  }

  @override
  String get a11yShapeI1 => 'Single dot';

  @override
  String get a11yShapeI2 => '2-cell bar';

  @override
  String get a11yShapeI3 => '3-cell bar';

  @override
  String get a11yShapeI4 => '4-cell bar';

  @override
  String get a11yShapeI5 => '5-cell bar';

  @override
  String get a11yShapeO2 => '2 by 2 square';

  @override
  String get a11yShapeO3 => '3 by 3 square';

  @override
  String get a11yShapeL3 => 'Small corner';

  @override
  String get a11yShapeL4 => 'L-shape';

  @override
  String get a11yShapeJ4 => 'J-shape';

  @override
  String get a11yShapeT4 => 'T-shape';

  @override
  String get a11yShapeS4 => 'S-zigzag';

  @override
  String get a11yShapeZ4 => 'Z-zigzag';

  @override
  String get a11yShapeR23 => '2 by 3 rectangle';

  @override
  String get a11yShapeP5 => 'Plus cross';

  @override
  String get a11yShapeC5 => 'Big corner';

  @override
  String get a11yShapeU5 => 'U-shape';

  @override
  String get a11yShapeV5 => 'Thumb block';

  @override
  String get a11yShapeW5 => 'Staircase';

  @override
  String get a11yShapeL5 => 'Long L-shape';

  @override
  String get a11yShapeT5 => 'Tall T-shape';

  @override
  String gameComboLabel(int count) {
    return 'COMBO x$count';
  }

  @override
  String gameStreakLabel(int count) {
    return 'STREAK $count';
  }

  @override
  String get gamePerfectClearPopup => 'PERFECT!';

  @override
  String gameRescueCountdown(int seconds) {
    return '${seconds}s left';
  }

  @override
  String get webStagingDemoBanner =>
      'Web Preview · Simulated ads & demo billing (no real charges)';

  @override
  String get settingsCopiedSupportId => 'Support ID copied to clipboard.';

  @override
  String get settingsCopyUrl => 'Copy URL';

  @override
  String get settingsOptOutFailed =>
      'Could not update leaderboard privacy setting. Please check your connection and try again.';

  @override
  String get settingsDisplayNameFailed =>
      'Could not update display name right now. Please check your connection and try again.';

  @override
  String get pauseRestartConfirmBody =>
      'Restarting will abandon your current board and start a fresh run from zero.';

  @override
  String get pauseQuitConfirmBody =>
      'Quitting will end your current run and return to Home. Any moves placed so far will be scored.';

  @override
  String get dailyScoredNoRestartNote =>
      'Scored Daily Challenge allows 1 attempt per day and cannot be restarted.';

  @override
  String get rewardedDailyCapReached =>
      'Daily rewarded ad limit reached. Come back tomorrow!';

  @override
  String get shopWebDemoNotice =>
      'Web Preview Mode: purchases are simulated for testing with no real payment. Real purchases require Google Play on Android.';
}
