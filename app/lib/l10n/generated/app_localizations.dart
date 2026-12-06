import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_id.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('id'),
  ];

  /// Application brand name
  ///
  /// In en, this message translates to:
  /// **'KuboSnap'**
  String get appTitle;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Crisp 8x8 block puzzle'**
  String get appTagline;

  /// No description provided for @playClassic.
  ///
  /// In en, this message translates to:
  /// **'Play Classic'**
  String get playClassic;

  /// No description provided for @dailyChallenge.
  ///
  /// In en, this message translates to:
  /// **'Daily Challenge'**
  String get dailyChallenge;

  /// No description provided for @practiceMode.
  ///
  /// In en, this message translates to:
  /// **'Practice Mode'**
  String get practiceMode;

  /// No description provided for @league.
  ///
  /// In en, this message translates to:
  /// **'League'**
  String get league;

  /// No description provided for @shop.
  ///
  /// In en, this message translates to:
  /// **'Shop'**
  String get shop;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @restart.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get restart;

  /// No description provided for @quit.
  ///
  /// In en, this message translates to:
  /// **'Quit'**
  String get quit;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @claim.
  ///
  /// In en, this message translates to:
  /// **'Claim'**
  String get claim;

  /// No description provided for @claimed.
  ///
  /// In en, this message translates to:
  /// **'Claimed'**
  String get claimed;

  /// No description provided for @owned.
  ///
  /// In en, this message translates to:
  /// **'Owned'**
  String get owned;

  /// No description provided for @equipped.
  ///
  /// In en, this message translates to:
  /// **'Equipped'**
  String get equipped;

  /// No description provided for @equip.
  ///
  /// In en, this message translates to:
  /// **'Equip'**
  String get equip;

  /// No description provided for @free.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get free;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @missions.
  ///
  /// In en, this message translates to:
  /// **'Missions'**
  String get missions;

  /// No description provided for @achievements.
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get achievements;

  /// No description provided for @scoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get scoreLabel;

  /// No description provided for @bestScoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get bestScoreLabel;

  /// No description provided for @bestScoreFull.
  ///
  /// In en, this message translates to:
  /// **'Best Score'**
  String get bestScoreFull;

  /// Multi-line clear combo badge
  ///
  /// In en, this message translates to:
  /// **'COMBO x{count}'**
  String comboBadge(int count);

  /// Consecutive clear streak badge
  ///
  /// In en, this message translates to:
  /// **'STREAK {count}'**
  String streakBadge(int count);

  /// No description provided for @perfectClear.
  ///
  /// In en, this message translates to:
  /// **'PERFECT CLEAR!'**
  String get perfectClear;

  /// Numeric coin balance label
  ///
  /// In en, this message translates to:
  /// **'{count}'**
  String coinsCount(int count);

  /// Coin count with unit
  ///
  /// In en, this message translates to:
  /// **'{count} Coins'**
  String coinsWithLabel(int count);

  /// Player level badge
  ///
  /// In en, this message translates to:
  /// **'Lv. {level}'**
  String levelBadge(int level);

  /// No description provided for @linesClearedLabel.
  ///
  /// In en, this message translates to:
  /// **'Lines'**
  String get linesClearedLabel;

  /// Experience points gained
  ///
  /// In en, this message translates to:
  /// **'+{xp} XP'**
  String xpGain(int xp);

  /// Level up banner
  ///
  /// In en, this message translates to:
  /// **'Level Up! Lv. {level}'**
  String levelUpTitle(int level);

  /// Coins earned summary
  ///
  /// In en, this message translates to:
  /// **'+{coins} Coins'**
  String coinsEarned(int coins);

  /// Onboarding step indicator
  ///
  /// In en, this message translates to:
  /// **'Step {current} of {total}'**
  String ftueStepLabel(int current, int total);

  /// No description provided for @ftueStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Drag & Place'**
  String get ftueStep1Title;

  /// No description provided for @ftueStep1Body.
  ///
  /// In en, this message translates to:
  /// **'Drag blocks onto the board. Fill a row or column to clear it.'**
  String get ftueStep1Body;

  /// No description provided for @ftueStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Try It Yourself'**
  String get ftueStep2Title;

  /// No description provided for @ftueStep2Body.
  ///
  /// In en, this message translates to:
  /// **'Try placing these 3 blocks to clear a line!'**
  String get ftueStep2Body;

  /// No description provided for @ftueStep2Success.
  ///
  /// In en, this message translates to:
  /// **'Great clear!'**
  String get ftueStep2Success;

  /// No description provided for @ftueStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Combos & Streaks'**
  String get ftueStep3Title;

  /// No description provided for @ftueStep3Body.
  ///
  /// In en, this message translates to:
  /// **'Combo = multiple lines at once. Streak = consecutive clears!'**
  String get ftueStep3Body;

  /// No description provided for @ftueStartPlaying.
  ///
  /// In en, this message translates to:
  /// **'Start Playing'**
  String get ftueStartPlaying;

  /// No description provided for @gameOverTitle.
  ///
  /// In en, this message translates to:
  /// **'Game Over'**
  String get gameOverTitle;

  /// No description provided for @newBestBadge.
  ///
  /// In en, this message translates to:
  /// **'New Best!'**
  String get newBestBadge;

  /// No description provided for @rescueTitle.
  ///
  /// In en, this message translates to:
  /// **'Rescue Your Run?'**
  String get rescueTitle;

  /// No description provided for @rescueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Clear 2 fullest rows & keep your score'**
  String get rescueSubtitle;

  /// No description provided for @rescueWatchAd.
  ///
  /// In en, this message translates to:
  /// **'Watch Ad (~30s)'**
  String get rescueWatchAd;

  /// No description provided for @rescueUseCoins.
  ///
  /// In en, this message translates to:
  /// **'Use 250 Coins'**
  String get rescueUseCoins;

  /// Coin rescue button with dynamic coin cost
  ///
  /// In en, this message translates to:
  /// **'Use {coins} Coins'**
  String rescueUseCoinsAmount(int coins);

  /// No description provided for @rescueNoThanks.
  ///
  /// In en, this message translates to:
  /// **'No Thanks / Finish Run'**
  String get rescueNoThanks;

  /// Optional rewarded ad double coins button
  ///
  /// In en, this message translates to:
  /// **'Double Coins (+{coins})'**
  String doubleCoinsButton(int coins);

  /// Explicit rewarded ad disclosure for double coins
  ///
  /// In en, this message translates to:
  /// **'Watch Ad (~30s) for +{coins} Coins'**
  String doubleCoinsAdLabel(int coins);

  /// No description provided for @playAgain.
  ///
  /// In en, this message translates to:
  /// **'Play Again'**
  String get playAgain;

  /// No description provided for @finalScoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Final Score'**
  String get finalScoreLabel;

  /// Lines cleared summary on result screen
  ///
  /// In en, this message translates to:
  /// **'{count} lines cleared'**
  String linesClearedCount(int count);

  /// No description provided for @maxComboLabel.
  ///
  /// In en, this message translates to:
  /// **'Max Combo'**
  String get maxComboLabel;

  /// No description provided for @maxStreakLabel.
  ///
  /// In en, this message translates to:
  /// **'Max Streak'**
  String get maxStreakLabel;

  /// No description provided for @adUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Ad not available right now.'**
  String get adUnavailable;

  /// Optional rewarded daily gift button
  ///
  /// In en, this message translates to:
  /// **'Daily Gift (+{coins} Coins)'**
  String dailyGiftButton(int coins);

  /// Remaining daily gift count
  ///
  /// In en, this message translates to:
  /// **'{remaining} of {total} left today'**
  String dailyGiftRemaining(int remaining, int total);

  /// No description provided for @dailyChallengeTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Challenge'**
  String get dailyChallengeTitle;

  /// No description provided for @dailyChallengeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Same board for every player today.'**
  String get dailyChallengeSubtitle;

  /// Countdown to next daily reset
  ///
  /// In en, this message translates to:
  /// **'Resets in {time}'**
  String dailyResetsIn(String time);

  /// No description provided for @dailyScoredAttemptNotice.
  ///
  /// In en, this message translates to:
  /// **'1 Scored Attempt per day. Score 1,000+ to earn 100 coins (+50 in top 50%).'**
  String get dailyScoredAttemptNotice;

  /// No description provided for @dailyAlreadyCompleted.
  ///
  /// In en, this message translates to:
  /// **'Already Completed Today'**
  String get dailyAlreadyCompleted;

  /// No description provided for @dailyStartScored.
  ///
  /// In en, this message translates to:
  /// **'Start Scored Attempt'**
  String get dailyStartScored;

  /// No description provided for @dailyPracticeUnlimited.
  ///
  /// In en, this message translates to:
  /// **'Practice Unlimited'**
  String get dailyPracticeUnlimited;

  /// No description provided for @dailyPracticeNotice.
  ///
  /// In en, this message translates to:
  /// **'Practice runs do not count toward today\'s rank.'**
  String get dailyPracticeNotice;

  /// Compact daily challenge streak badge
  ///
  /// In en, this message translates to:
  /// **'{days}d'**
  String dailyStreakBadge(int days);

  /// Full daily streak label
  ///
  /// In en, this message translates to:
  /// **'Daily Streak: {days} days'**
  String dailyStreakLabel(int days);

  /// Monthly grace token counter
  ///
  /// In en, this message translates to:
  /// **'{count} Grace Token'**
  String graceTokenBadge(int count);

  /// No description provided for @graceTokenInfo.
  ///
  /// In en, this message translates to:
  /// **'Protects 1 missed day each month. Free for everyone, never sold.'**
  String get graceTokenInfo;

  /// No description provided for @dailyLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Login'**
  String get dailyLoginTitle;

  /// Daily login cycle day label (1..7)
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String dailyLoginDay(int day);

  /// Claim daily login reward button
  ///
  /// In en, this message translates to:
  /// **'Claim +{coins} Coins'**
  String dailyLoginClaim(int coins);

  /// Daily challenge percentile rank
  ///
  /// In en, this message translates to:
  /// **'Top {percent}%'**
  String dailyTopPercentile(int percent);

  /// No description provided for @dailyMissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Missions'**
  String get dailyMissionsTitle;

  /// Progress counter for a daily mission
  ///
  /// In en, this message translates to:
  /// **'{current} / {target}'**
  String missionProgress(int current, int target);

  /// Daily mission: clear lines
  ///
  /// In en, this message translates to:
  /// **'Clear {target} lines'**
  String missionClearLines(int target);

  /// Daily mission: play runs
  ///
  /// In en, this message translates to:
  /// **'Play {target} runs'**
  String missionPlayRuns(int target);

  /// Daily mission: reach combo
  ///
  /// In en, this message translates to:
  /// **'Reach a x{target} combo'**
  String missionReachCombo(int target);

  /// Daily mission: score in one run
  ///
  /// In en, this message translates to:
  /// **'Score {target} in a single run'**
  String missionScoreInRun(int target);

  /// Daily mission: reach clear streak
  ///
  /// In en, this message translates to:
  /// **'Reach a {target}-clear streak'**
  String missionReachStreak(int target);

  /// No description provided for @achievementsTitle.
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get achievementsTitle;

  /// No description provided for @achLines100Title.
  ///
  /// In en, this message translates to:
  /// **'Line Sweeper'**
  String get achLines100Title;

  /// No description provided for @achLines100Desc.
  ///
  /// In en, this message translates to:
  /// **'Clear 100 total lines.'**
  String get achLines100Desc;

  /// No description provided for @achCombo4Title.
  ///
  /// In en, this message translates to:
  /// **'Quad Cascade'**
  String get achCombo4Title;

  /// No description provided for @achCombo4Desc.
  ///
  /// In en, this message translates to:
  /// **'Clear 4 or more lines in a single placement.'**
  String get achCombo4Desc;

  /// No description provided for @achStreak10Title.
  ///
  /// In en, this message translates to:
  /// **'Unbroken Flow'**
  String get achStreak10Title;

  /// No description provided for @achStreak10Desc.
  ///
  /// In en, this message translates to:
  /// **'Reach a 10-placement clear streak.'**
  String get achStreak10Desc;

  /// No description provided for @achPerfectClearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clean Slate'**
  String get achPerfectClearTitle;

  /// No description provided for @achPerfectClearDesc.
  ///
  /// In en, this message translates to:
  /// **'Clear every cell on the board.'**
  String get achPerfectClearDesc;

  /// No description provided for @achScore10kTitle.
  ///
  /// In en, this message translates to:
  /// **'Ten Thousand Club'**
  String get achScore10kTitle;

  /// No description provided for @achScore10kDesc.
  ///
  /// In en, this message translates to:
  /// **'Reach a score of 10,000 in a single run.'**
  String get achScore10kDesc;

  /// No description provided for @achScore25kTitle.
  ///
  /// In en, this message translates to:
  /// **'Master Architect'**
  String get achScore25kTitle;

  /// No description provided for @achScore25kDesc.
  ///
  /// In en, this message translates to:
  /// **'Reach a score of 25,000 in a single run.'**
  String get achScore25kDesc;

  /// No description provided for @achDailyStreak7Title.
  ///
  /// In en, this message translates to:
  /// **'Weekly Regular'**
  String get achDailyStreak7Title;

  /// No description provided for @achDailyStreak7Desc.
  ///
  /// In en, this message translates to:
  /// **'Complete the Daily Challenge 7 days in a row.'**
  String get achDailyStreak7Desc;

  /// No description provided for @achRuns50Title.
  ///
  /// In en, this message translates to:
  /// **'Dedicated Puzzler'**
  String get achRuns50Title;

  /// No description provided for @achRuns50Desc.
  ///
  /// In en, this message translates to:
  /// **'Complete 50 runs.'**
  String get achRuns50Desc;

  /// No description provided for @achAllThemesTitle.
  ///
  /// In en, this message translates to:
  /// **'Style Collector'**
  String get achAllThemesTitle;

  /// No description provided for @achAllThemesDesc.
  ///
  /// In en, this message translates to:
  /// **'Unlock all 4 board themes.'**
  String get achAllThemesDesc;

  /// No description provided for @achScore5kNoRescueTitle.
  ///
  /// In en, this message translates to:
  /// **'Pure Precision'**
  String get achScore5kNoRescueTitle;

  /// No description provided for @achScore5kNoRescueDesc.
  ///
  /// In en, this message translates to:
  /// **'Score 5,000+ in a single run without using Rescue.'**
  String get achScore5kNoRescueDesc;

  /// No description provided for @leagueWeeklyTab.
  ///
  /// In en, this message translates to:
  /// **'Weekly League'**
  String get leagueWeeklyTab;

  /// No description provided for @leagueDailyTab.
  ///
  /// In en, this message translates to:
  /// **'Daily Rank'**
  String get leagueDailyTab;

  /// No description provided for @leagueFriendsTab.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get leagueFriendsTab;

  /// No description provided for @leagueViewButton.
  ///
  /// In en, this message translates to:
  /// **'View League'**
  String get leagueViewButton;

  /// No description provided for @tierBronze.
  ///
  /// In en, this message translates to:
  /// **'Bronze'**
  String get tierBronze;

  /// No description provided for @tierSilver.
  ///
  /// In en, this message translates to:
  /// **'Silver'**
  String get tierSilver;

  /// No description provided for @tierGold.
  ///
  /// In en, this message translates to:
  /// **'Gold'**
  String get tierGold;

  /// No description provided for @tierPlatinum.
  ///
  /// In en, this message translates to:
  /// **'Platinum'**
  String get tierPlatinum;

  /// No description provided for @tierDiamond.
  ///
  /// In en, this message translates to:
  /// **'Diamond'**
  String get tierDiamond;

  /// Player rank out of cohort total
  ///
  /// In en, this message translates to:
  /// **'Rank #{rank} / {total}'**
  String leagueRankSummary(int rank, int total);

  /// No description provided for @leagueYouLabel.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get leagueYouLabel;

  /// Mandatory hard-coded bot badge label (always Pacer)
  ///
  /// In en, this message translates to:
  /// **'Pacer'**
  String get pacerBadgeLabel;

  /// No description provided for @pacerDisclosureNote.
  ///
  /// In en, this message translates to:
  /// **'Pacers are labeled practice bots added when cohorts are small. They never win rewards and are replaced as real players join.'**
  String get pacerDisclosureNote;

  /// No description provided for @leagueHowRankingWorks.
  ///
  /// In en, this message translates to:
  /// **'How Ranking Works'**
  String get leagueHowRankingWorks;

  /// No description provided for @leagueHowRankingBody.
  ///
  /// In en, this message translates to:
  /// **'Weekly League ranks your best single Classic run in a cohort of up to 50 players. Ties are broken by earliest submission, fewer rescues, and more lines cleared. Top 10 promote; bottom 10 demote (except Bronze).'**
  String get leagueHowRankingBody;

  /// No description provided for @leaguePromotionZone.
  ///
  /// In en, this message translates to:
  /// **'Promotion Zone (Top 10)'**
  String get leaguePromotionZone;

  /// No description provided for @leagueSafeZone.
  ///
  /// In en, this message translates to:
  /// **'Safe Zone'**
  String get leagueSafeZone;

  /// No description provided for @leagueDemotionZone.
  ///
  /// In en, this message translates to:
  /// **'Demotion Zone (Bottom 10)'**
  String get leagueDemotionZone;

  /// No description provided for @leagueOptOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Hide Me from Public Leaderboards'**
  String get leagueOptOutTitle;

  /// No description provided for @leagueOptOutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You can still view standings, but your name and score stay private.'**
  String get leagueOptOutSubtitle;

  /// No description provided for @leagueEditDisplayName.
  ///
  /// In en, this message translates to:
  /// **'Edit Display Name'**
  String get leagueEditDisplayName;

  /// No description provided for @leagueDisplayNameHint.
  ///
  /// In en, this message translates to:
  /// **'Up to 14 characters (letters, numbers, spaces)'**
  String get leagueDisplayNameHint;

  /// No description provided for @leagueDisplayNameUpdated.
  ///
  /// In en, this message translates to:
  /// **'Display name updated.'**
  String get leagueDisplayNameUpdated;

  /// No description provided for @nameErrorEmpty.
  ///
  /// In en, this message translates to:
  /// **'Display name cannot be empty.'**
  String get nameErrorEmpty;

  /// No description provided for @nameErrorTooLong.
  ///
  /// In en, this message translates to:
  /// **'Display name must be 14 characters or fewer.'**
  String get nameErrorTooLong;

  /// No description provided for @nameErrorUrlBlocked.
  ///
  /// In en, this message translates to:
  /// **'Links and domains are not allowed in display names.'**
  String get nameErrorUrlBlocked;

  /// No description provided for @nameErrorPhoneBlocked.
  ///
  /// In en, this message translates to:
  /// **'Phone numbers are not allowed in display names.'**
  String get nameErrorPhoneBlocked;

  /// No description provided for @nameErrorInvalidChars.
  ///
  /// In en, this message translates to:
  /// **'Use only letters, numbers, spaces, hyphens, or underscores.'**
  String get nameErrorInvalidChars;

  /// No description provided for @nameErrorBlockedTerm.
  ///
  /// In en, this message translates to:
  /// **'That display name is not allowed. Please choose another.'**
  String get nameErrorBlockedTerm;

  /// No description provided for @leagueReportPlayer.
  ///
  /// In en, this message translates to:
  /// **'Report Player'**
  String get leagueReportPlayer;

  /// No description provided for @leagueReportConfirm.
  ///
  /// In en, this message translates to:
  /// **'Submit Report'**
  String get leagueReportConfirm;

  /// No description provided for @leagueReportSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Report submitted. Thank you for helping keep KuboSnap fair.'**
  String get leagueReportSubmitted;

  /// No description provided for @reportReasonOffensiveName.
  ///
  /// In en, this message translates to:
  /// **'Offensive or inappropriate name'**
  String get reportReasonOffensiveName;

  /// No description provided for @reportReasonSuspectedCheat.
  ///
  /// In en, this message translates to:
  /// **'Suspected unfair score'**
  String get reportReasonSuspectedCheat;

  /// No description provided for @reportReasonImpersonation.
  ///
  /// In en, this message translates to:
  /// **'Impersonation or spam'**
  String get reportReasonImpersonation;

  /// No description provided for @leagueBlockPlayer.
  ///
  /// In en, this message translates to:
  /// **'Block Player'**
  String get leagueBlockPlayer;

  /// Confirmation prompt before blocking a player
  ///
  /// In en, this message translates to:
  /// **'Hide {name} from your leaderboard view?'**
  String leagueBlockConfirm(String name);

  /// Snackbar after blocking a player
  ///
  /// In en, this message translates to:
  /// **'{name} has been hidden from your view.'**
  String leaguePlayerBlocked(String name);

  /// No description provided for @leagueEmptyNoRuns.
  ///
  /// In en, this message translates to:
  /// **'Play 1 Classic run to enter this week\'s league.'**
  String get leagueEmptyNoRuns;

  /// No description provided for @leagueEmptyCohortFilling.
  ///
  /// In en, this message translates to:
  /// **'League cohort is filling up. Check back soon.'**
  String get leagueEmptyCohortFilling;

  /// No description provided for @leagueLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading leaderboard...'**
  String get leagueLoading;

  /// No description provided for @leagueErrorLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load leaderboard. Please try again.'**
  String get leagueErrorLoad;

  /// Offline cache timestamp on leaderboard
  ///
  /// In en, this message translates to:
  /// **'Last updated: {time}'**
  String leagueOfflineLastUpdated(String time);

  /// No description provided for @leagueSeasonEnded.
  ///
  /// In en, this message translates to:
  /// **'A new season has started. View last week\'s results.'**
  String get leagueSeasonEnded;

  /// No description provided for @leagueMaintenanceNotice.
  ///
  /// In en, this message translates to:
  /// **'League is temporarily unavailable for maintenance. Core gameplay continues normally.'**
  String get leagueMaintenanceNotice;

  /// No description provided for @leagueFriendsEmptyNotice.
  ///
  /// In en, this message translates to:
  /// **'Friends leaderboard is opt-in and coming soon. No fake friends are ever shown.'**
  String get leagueFriendsEmptyNotice;

  /// No description provided for @leagueReplayPending.
  ///
  /// In en, this message translates to:
  /// **'Verifying'**
  String get leagueReplayPending;

  /// Screen reader announcement for a leaderboard row
  ///
  /// In en, this message translates to:
  /// **'Rank {rank} of {total}, {name}, {score} points'**
  String leagueEntryRowSemantics(
    int rank,
    int total,
    String name,
    String score,
  );

  /// No description provided for @shopTitle.
  ///
  /// In en, this message translates to:
  /// **'Shop'**
  String get shopTitle;

  /// No description provided for @shopSectionFeatured.
  ///
  /// In en, this message translates to:
  /// **'Featured'**
  String get shopSectionFeatured;

  /// No description provided for @shopSectionCoins.
  ///
  /// In en, this message translates to:
  /// **'Coin Packs'**
  String get shopSectionCoins;

  /// No description provided for @shopSectionThemes.
  ///
  /// In en, this message translates to:
  /// **'Board Themes'**
  String get shopSectionThemes;

  /// No description provided for @shopRemoveAdsTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Ads'**
  String get shopRemoveAdsTitle;

  /// No description provided for @shopRemoveAdsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Removes forced interstitial and banner ads. Rewarded ads remain optional.'**
  String get shopRemoveAdsSubtitle;

  /// No description provided for @skuRemoveAdsTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Ads'**
  String get skuRemoveAdsTitle;

  /// No description provided for @skuRemoveAdsDesc.
  ///
  /// In en, this message translates to:
  /// **'Removes forced interstitial and banner ads. Rewarded ads remain optional.'**
  String get skuRemoveAdsDesc;

  /// No description provided for @skuRemoveAdsBundleTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Ads Bundle'**
  String get skuRemoveAdsBundleTitle;

  /// No description provided for @skuRemoveAdsBundleDesc.
  ///
  /// In en, this message translates to:
  /// **'Remove forced ads + 1,000 Coins + Sunset Theme (grants Neon Theme if Sunset is already owned).'**
  String get skuRemoveAdsBundleDesc;

  /// No description provided for @skuCoins500Title.
  ///
  /// In en, this message translates to:
  /// **'500 Coins'**
  String get skuCoins500Title;

  /// No description provided for @skuCoins500Desc.
  ///
  /// In en, this message translates to:
  /// **'Starter coin pouch for cosmetic themes and rescues.'**
  String get skuCoins500Desc;

  /// No description provided for @skuCoins1500Title.
  ///
  /// In en, this message translates to:
  /// **'1,650 Coins (+10%)'**
  String get skuCoins1500Title;

  /// No description provided for @skuCoins1500Desc.
  ///
  /// In en, this message translates to:
  /// **'1,500 Coins plus 150 bonus coins.'**
  String get skuCoins1500Desc;

  /// No description provided for @skuCoins4000Title.
  ///
  /// In en, this message translates to:
  /// **'5,000 Coins (+25%)'**
  String get skuCoins4000Title;

  /// No description provided for @skuCoins4000Desc.
  ///
  /// In en, this message translates to:
  /// **'4,000 Coins plus 1,000 bonus coins.'**
  String get skuCoins4000Desc;

  /// No description provided for @skuThemeSunsetTitle.
  ///
  /// In en, this message translates to:
  /// **'Sunset Theme'**
  String get skuThemeSunsetTitle;

  /// No description provided for @skuThemeSunsetDesc.
  ///
  /// In en, this message translates to:
  /// **'Warm twilight board palette. Also unlockable for 2,500 Coins.'**
  String get skuThemeSunsetDesc;

  /// No description provided for @skuThemeNeonTitle.
  ///
  /// In en, this message translates to:
  /// **'Neon Theme'**
  String get skuThemeNeonTitle;

  /// No description provided for @skuThemeNeonDesc.
  ///
  /// In en, this message translates to:
  /// **'Crisp luminous dark-slate palette. Also unlockable for 2,500 Coins.'**
  String get skuThemeNeonDesc;

  /// No description provided for @skuThemeBundleTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme Bundle'**
  String get skuThemeBundleTitle;

  /// No description provided for @skuThemeBundleDesc.
  ///
  /// In en, this message translates to:
  /// **'Unlocks both Sunset and Neon cosmetic themes.'**
  String get skuThemeBundleDesc;

  /// No description provided for @skuStarterPackTitle.
  ///
  /// In en, this message translates to:
  /// **'Starter Pack'**
  String get skuStarterPackTitle;

  /// No description provided for @skuStarterPackDesc.
  ///
  /// In en, this message translates to:
  /// **'One-time pack: 800 Coins + Sunset Theme.'**
  String get skuStarterPackDesc;

  /// No description provided for @themeClassicTitle.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get themeClassicTitle;

  /// No description provided for @themeMonochromeTitle.
  ///
  /// In en, this message translates to:
  /// **'Monochrome'**
  String get themeMonochromeTitle;

  /// No description provided for @themeSunsetTitle.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get themeSunsetTitle;

  /// No description provided for @themeNeonTitle.
  ///
  /// In en, this message translates to:
  /// **'Neon'**
  String get themeNeonTitle;

  /// No description provided for @shopFreeAccessibilityThemesNote.
  ///
  /// In en, this message translates to:
  /// **'Classic and Monochrome themes are always free for every player.'**
  String get shopFreeAccessibilityThemesNote;

  /// Button to unlock a theme with in-game coins
  ///
  /// In en, this message translates to:
  /// **'Unlock ({coins} Coins)'**
  String shopUnlockWithCoins(int coins);

  /// No description provided for @shopConfirmPurchaseTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm Purchase'**
  String get shopConfirmPurchaseTitle;

  /// Explicit purchase confirmation dialog body
  ///
  /// In en, this message translates to:
  /// **'Buy {item} for {price}?'**
  String shopConfirmPurchaseBody(String item, String price);

  /// No description provided for @shopPendingPurchaseNotice.
  ///
  /// In en, this message translates to:
  /// **'Purchase is pending confirmation. Items unlock automatically once Google Play confirms payment.'**
  String get shopPendingPurchaseNotice;

  /// No description provided for @shopRestorePurchases.
  ///
  /// In en, this message translates to:
  /// **'Restore Purchases'**
  String get shopRestorePurchases;

  /// No description provided for @shopRestoreSuccess.
  ///
  /// In en, this message translates to:
  /// **'Purchases restored.'**
  String get shopRestoreSuccess;

  /// No description provided for @shopInsufficientCoins.
  ///
  /// In en, this message translates to:
  /// **'Insufficient coins. Earn more from runs, daily challenges, and missions.'**
  String get shopInsufficientCoins;

  /// Purchase completion confirmation
  ///
  /// In en, this message translates to:
  /// **'Unlocked {item}!'**
  String shopPurchaseSuccess(String item);

  /// No description provided for @shopPurchaseFailed.
  ///
  /// In en, this message translates to:
  /// **'Purchase could not be completed. No charge was applied.'**
  String get shopPurchaseFailed;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSectionAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio & Haptics'**
  String get settingsSectionAudio;

  /// No description provided for @settingsSectionAccessibility.
  ///
  /// In en, this message translates to:
  /// **'Accessibility'**
  String get settingsSectionAccessibility;

  /// No description provided for @settingsSectionAds.
  ///
  /// In en, this message translates to:
  /// **'Ad Preferences'**
  String get settingsSectionAds;

  /// No description provided for @settingsSectionLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsSectionLanguage;

  /// No description provided for @settingsSectionPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Legal'**
  String get settingsSectionPrivacy;

  /// No description provided for @settingMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get settingMusic;

  /// No description provided for @settingSfx.
  ///
  /// In en, this message translates to:
  /// **'Sound Effects'**
  String get settingSfx;

  /// No description provided for @settingHaptics.
  ///
  /// In en, this message translates to:
  /// **'Haptics'**
  String get settingHaptics;

  /// No description provided for @settingReducedMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduced Motion'**
  String get settingReducedMotion;

  /// No description provided for @settingReducedMotionDesc.
  ///
  /// In en, this message translates to:
  /// **'Disables screen shake, burst particles, and slow-motion effects.'**
  String get settingReducedMotionDesc;

  /// No description provided for @settingColorblindMode.
  ///
  /// In en, this message translates to:
  /// **'Colorblind Mode'**
  String get settingColorblindMode;

  /// No description provided for @colorblindOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get colorblindOff;

  /// No description provided for @colorblindSymbols.
  ///
  /// In en, this message translates to:
  /// **'Symbols'**
  String get colorblindSymbols;

  /// No description provided for @colorblindHighContrast.
  ///
  /// In en, this message translates to:
  /// **'High Contrast'**
  String get colorblindHighContrast;

  /// No description provided for @settingDisableRewardedAds.
  ///
  /// In en, this message translates to:
  /// **'Disable Optional Rewarded Ads'**
  String get settingDisableRewardedAds;

  /// No description provided for @settingDisableRewardedAdsDesc.
  ///
  /// In en, this message translates to:
  /// **'Available after purchasing Remove Ads. Hides optional rewarded ad buttons.'**
  String get settingDisableRewardedAdsDesc;

  /// No description provided for @settingLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingLanguage;

  /// No description provided for @languageIndonesian.
  ///
  /// In en, this message translates to:
  /// **'Bahasa Indonesia'**
  String get languageIndonesian;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @quickA11yTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick Accessibility'**
  String get quickA11yTitle;

  /// No description provided for @quickA11yButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Accessibility options'**
  String get quickA11yButtonLabel;

  /// No description provided for @settingManageAdConsent.
  ///
  /// In en, this message translates to:
  /// **'Manage Ad Consent'**
  String get settingManageAdConsent;

  /// No description provided for @settingPrivacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get settingPrivacyPolicy;

  /// No description provided for @settingTermsOfService.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get settingTermsOfService;

  /// No description provided for @settingDeleteMyData.
  ///
  /// In en, this message translates to:
  /// **'Delete My Data'**
  String get settingDeleteMyData;

  /// No description provided for @deleteDataConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Your Data?'**
  String get deleteDataConfirmTitle;

  /// No description provided for @deleteDataConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This deletes your local save and requests removal of your anonymous leaderboard profile. This action cannot be undone.'**
  String get deleteDataConfirmBody;

  /// No description provided for @deleteDataConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Delete Permanently'**
  String get deleteDataConfirmButton;

  /// No description provided for @deleteDataSuccess.
  ///
  /// In en, this message translates to:
  /// **'Your data deletion request has been processed.'**
  String get deleteDataSuccess;

  /// No description provided for @consentTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Privacy Choices'**
  String get consentTitle;

  /// No description provided for @consentBody.
  ///
  /// In en, this message translates to:
  /// **'KuboSnap uses optional ads to stay free. Choose personalized or non-personalized ads below. You can change this anytime in Settings.'**
  String get consentBody;

  /// No description provided for @consentAcceptPersonalized.
  ///
  /// In en, this message translates to:
  /// **'Allow Personalized Ads'**
  String get consentAcceptPersonalized;

  /// No description provided for @consentUseNonPersonalized.
  ///
  /// In en, this message translates to:
  /// **'Use Non-Personalized Ads'**
  String get consentUseNonPersonalized;

  /// Screen reader textual summary of the 8x8 board
  ///
  /// In en, this message translates to:
  /// **'{emptyCount} empty cells, {occupiedCount} filled, fullest row has {fullest} blocks'**
  String semanticsBoardSummary(int emptyCount, int occupiedCount, int fullest);

  /// Screen reader description of a piece in the tray
  ///
  /// In en, this message translates to:
  /// **'Tray slot {slot}: {shapeName} block, {cells} cells'**
  String semanticsTrayPiece(int slot, String shapeName, int cells);

  /// Screen reader description of an empty tray slot
  ///
  /// In en, this message translates to:
  /// **'Tray slot {slot}: empty'**
  String semanticsTraySlotEmpty(int slot);

  /// Screen reader description of current and best score
  ///
  /// In en, this message translates to:
  /// **'Score {score}, best {best}'**
  String semanticsScoreSummary(int score, int best);

  /// Title of the neutral age-screening gate shown before ad/consent setup
  ///
  /// In en, this message translates to:
  /// **'Confirm Your Birth Year'**
  String get ageGateTitle;

  /// Neutral explanation text on the age-screening screen
  ///
  /// In en, this message translates to:
  /// **'Enter your birth year so KuboSnap can apply the right privacy, advertising, and leaderboard protections for your age.'**
  String get ageGateBody;

  /// Label for the birth year input or picker on the age-screening screen
  ///
  /// In en, this message translates to:
  /// **'Birth Year'**
  String get ageGatePromptYear;

  /// Confirm button label on the age-screening screen
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get ageGateConfirm;

  /// Notice explaining protections enabled for players under 13
  ///
  /// In en, this message translates to:
  /// **'Players under 13 use Child-Safe Mode: personalized ads, behavioral analytics, public leaderboards, and custom display names are turned off automatically.'**
  String get ageGateChildNotice;

  /// Hint or dropdown prompt asking the user to pick their birth year
  ///
  /// In en, this message translates to:
  /// **'Select your birth year'**
  String get ageGateSelectYear;

  /// Badge displayed in settings or profile when under-13 protections are active
  ///
  /// In en, this message translates to:
  /// **'Under 13 · Child-Safe Mode'**
  String get ageGateUnder13Badge;

  /// Accurate offline Privacy Policy summary shown in the in-app Privacy Policy dialog
  ///
  /// In en, this message translates to:
  /// **'KuboSnap collects the minimum data needed to run fairly and safely.\n\n• Anonymous Account: We use an anonymous Firebase Auth ID to sync scores and prevent cheating — no email, phone number, or real name is required.\n• Local Save & Preferences: Game progress, themes, and accessibility settings are stored locally on your device.\n• Ads & Consent: Ads load only after your consent choice (GDPR / UU PDP). Players under 13 receive only non-personalized G-rated ads, with behavioral analytics and public leaderboards disabled.\n• Analytics: Telemetry is scrubbed of personal identifiers and requires consent (and age 13+).\n• Your Rights & Deletion: You can update ad preferences or permanently delete your server profile, leaderboard entries, and anonymous ID anytime in Settings → Delete My Data.'**
  String get privacyPolicySummaryBody;

  /// Accurate offline Terms of Service summary shown in the in-app Terms of Service dialog
  ///
  /// In en, this message translates to:
  /// **'By playing KuboSnap, you agree to these core terms:\n\n• Fair Play: Ranked Classic and Daily Challenge runs include deterministic replay verification. Forged scores, tampering, or abusive display names may result in score rejection or leaderboard restriction.\n• Pacer Transparency: When league cohorts are small, clearly labeled \"Pacer\" benchmark entries may fill empty slots. Pacers never claim human coin rewards.\n• In-App Purchases: All purchases are processed securely by Google Play Billing and verified server-side. Remove Ads removes forced interstitial and banner ads; rewarded ads remain optional. Refunds follow Google Play policies.\n• Age & Safety: Players under 13 play in Child-Safe Mode without public leaderboards or personalized ads.\n• Support & Appeals: Contact support with your anonymous Support ID found in Settings → About.'**
  String get termsOfServiceSummaryBody;

  /// Canonical Privacy Policy HTTPS URL
  ///
  /// In en, this message translates to:
  /// **'https://kubosnap.app/privacy'**
  String get privacyPolicyUrlLabel;

  /// Canonical Terms of Service HTTPS URL
  ///
  /// In en, this message translates to:
  /// **'https://kubosnap.app/terms'**
  String get termsOfServiceUrlLabel;

  /// Settings menu tile title opening Flutter open-source license attributions
  ///
  /// In en, this message translates to:
  /// **'Open Source Licenses'**
  String get settingsLicensesTitle;

  /// Settings menu tile subtitle for Open Source Licenses
  ///
  /// In en, this message translates to:
  /// **'View third-party package licenses and notices.'**
  String get settingsLicensesSubtitle;

  /// Settings menu tile title for app version and support ID
  ///
  /// In en, this message translates to:
  /// **'About & Support ID'**
  String get settingsAboutTitle;

  /// Label above the copyable anonymous Firebase/support identifier
  ///
  /// In en, this message translates to:
  /// **'Anonymous Support ID'**
  String get settingsSupportIdLabel;

  /// Action button to copy the anonymous support ID to clipboard
  ///
  /// In en, this message translates to:
  /// **'Copy ID'**
  String get settingsCopyId;

  /// Honest error shown when server data deletion fails or is offline
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server to delete your online data. Please connect to the internet and try again.'**
  String get settingsDeleteFailed;

  /// Heading displayed when leaderboards are disabled via Remote Config or fail-closed guard
  ///
  /// In en, this message translates to:
  /// **'League Under Maintenance'**
  String get leagueMaintenanceTitle;

  /// Body copy when leaderboards are paused for maintenance
  ///
  /// In en, this message translates to:
  /// **'Online leaderboards are temporarily paused for maintenance. Your Classic and Daily gameplay continue normally.'**
  String get leagueMaintenanceBody;

  /// Heading shown when an under-13 Child-Safe Mode player opens the League view
  ///
  /// In en, this message translates to:
  /// **'Public Leaderboards Disabled'**
  String get leagueMinorBlockedTitle;

  /// Explanation shown when public leaderboards are disabled for under-13 accounts
  ///
  /// In en, this message translates to:
  /// **'To protect players under 13, public leaderboards and custom display names are turned off in Child-Safe Mode. Enjoy Classic and Daily Challenge offline anytime!'**
  String get leagueMinorBlockedBody;

  /// Error snackbar shown when reportPlayer returns false
  ///
  /// In en, this message translates to:
  /// **'Could not submit report right now. Please check your connection and try again.'**
  String get leagueReportFailed;

  /// Success snackbar shown only after reportPlayer succeeds on the server
  ///
  /// In en, this message translates to:
  /// **'Report submitted. Thank you for helping keep KuboSnap fair.'**
  String get leagueReportSuccess;

  /// Short pill badge for top-10 promotion zone rows
  ///
  /// In en, this message translates to:
  /// **'Promote'**
  String get leagueBadgePromotion;

  /// Short pill badge for safe-zone rows
  ///
  /// In en, this message translates to:
  /// **'Safe'**
  String get leagueBadgeSafe;

  /// Short pill badge for bottom-10 demotion zone rows
  ///
  /// In en, this message translates to:
  /// **'Demote'**
  String get leagueBadgeDemotion;

  /// Feedback shown when Restore Purchases completes with zero restorable items
  ///
  /// In en, this message translates to:
  /// **'No previous non-consumable purchases were found for this account.'**
  String get shopRestoreNoneFound;

  /// Feedback showing exact count of restored non-consumable purchases
  ///
  /// In en, this message translates to:
  /// **'Restored {count} purchase(s).'**
  String shopRestoreCount(int count);

  /// Accessibility status word when a tray piece has already been placed
  ///
  /// In en, this message translates to:
  /// **'Placed'**
  String get a11yPiecePlaced;

  /// Accessibility status word when a tray piece can legally fit on the board
  ///
  /// In en, this message translates to:
  /// **'placeable'**
  String get a11yPieceStatusPlaceable;

  /// Accessibility status word when a tray piece cannot fit anywhere on the board
  ///
  /// In en, this message translates to:
  /// **'blocked'**
  String get a11yPieceStatusBlocked;

  /// Localized screen reader summary of a single tray piece
  ///
  /// In en, this message translates to:
  /// **'{name}, {cells} cells, {status}'**
  String a11yPieceSummary(String name, int cells, String status);

  /// Localized live screen reader summary of the 8x8 puzzle board
  ///
  /// In en, this message translates to:
  /// **'{filled} of 64 cells filled, row {row} is fullest, {available} of 3 tray pieces placeable'**
  String a11yBoardSummary(int filled, int row, int available);

  /// Accessible shape name for piece I1 (1x1)
  ///
  /// In en, this message translates to:
  /// **'Single dot'**
  String get a11yShapeI1;

  /// Accessible shape name for piece I2 (1x2)
  ///
  /// In en, this message translates to:
  /// **'2-cell bar'**
  String get a11yShapeI2;

  /// Accessible shape name for piece I3 (1x3)
  ///
  /// In en, this message translates to:
  /// **'3-cell bar'**
  String get a11yShapeI3;

  /// Accessible shape name for piece I4 (1x4)
  ///
  /// In en, this message translates to:
  /// **'4-cell bar'**
  String get a11yShapeI4;

  /// Accessible shape name for piece I5 (1x5)
  ///
  /// In en, this message translates to:
  /// **'5-cell bar'**
  String get a11yShapeI5;

  /// Accessible shape name for piece O2 (2x2)
  ///
  /// In en, this message translates to:
  /// **'2 by 2 square'**
  String get a11yShapeO2;

  /// Accessible shape name for piece O3 (3x3)
  ///
  /// In en, this message translates to:
  /// **'3 by 3 square'**
  String get a11yShapeO3;

  /// Accessible shape name for piece L3 (3-cell L corner)
  ///
  /// In en, this message translates to:
  /// **'Small corner'**
  String get a11yShapeL3;

  /// Accessible shape name for piece L4 (4-cell L)
  ///
  /// In en, this message translates to:
  /// **'L-shape'**
  String get a11yShapeL4;

  /// Accessible shape name for piece J4 (4-cell J)
  ///
  /// In en, this message translates to:
  /// **'J-shape'**
  String get a11yShapeJ4;

  /// Accessible shape name for piece T4 (4-cell T)
  ///
  /// In en, this message translates to:
  /// **'T-shape'**
  String get a11yShapeT4;

  /// Accessible shape name for piece S4 (4-cell S)
  ///
  /// In en, this message translates to:
  /// **'S-zigzag'**
  String get a11yShapeS4;

  /// Accessible shape name for piece Z4 (4-cell Z)
  ///
  /// In en, this message translates to:
  /// **'Z-zigzag'**
  String get a11yShapeZ4;

  /// Accessible shape name for piece R23 (2x3 rectangle)
  ///
  /// In en, this message translates to:
  /// **'2 by 3 rectangle'**
  String get a11yShapeR23;

  /// Accessible shape name for piece P5 (5-cell plus)
  ///
  /// In en, this message translates to:
  /// **'Plus cross'**
  String get a11yShapeP5;

  /// Accessible shape name for piece C5 (3x3 L corner)
  ///
  /// In en, this message translates to:
  /// **'Big corner'**
  String get a11yShapeC5;

  /// Accessible shape name for piece U5 (5-cell U)
  ///
  /// In en, this message translates to:
  /// **'U-shape'**
  String get a11yShapeU5;

  /// Accessible shape name for piece V5 (5-cell P-pentomino)
  ///
  /// In en, this message translates to:
  /// **'Thumb block'**
  String get a11yShapeV5;

  /// Accessible shape name for piece W5 (5-cell W-stair)
  ///
  /// In en, this message translates to:
  /// **'Staircase'**
  String get a11yShapeW5;

  /// Accessible shape name for piece L5 (5-cell long L)
  ///
  /// In en, this message translates to:
  /// **'Long L-shape'**
  String get a11yShapeL5;

  /// Accessible shape name for piece T5 (5-cell tall T)
  ///
  /// In en, this message translates to:
  /// **'Tall T-shape'**
  String get a11yShapeT5;

  /// Localized floating canvas popup for multi-line combos
  ///
  /// In en, this message translates to:
  /// **'COMBO x{count}'**
  String gameComboLabel(int count);

  /// Localized floating canvas popup for consecutive clear streaks
  ///
  /// In en, this message translates to:
  /// **'STREAK {count}'**
  String gameStreakLabel(int count);

  /// Localized floating canvas popup for clearing the entire board
  ///
  /// In en, this message translates to:
  /// **'PERFECT!'**
  String get gamePerfectClearPopup;

  /// Localized countdown label shown on the rescue offer screen
  ///
  /// In en, this message translates to:
  /// **'{seconds}s left'**
  String gameRescueCountdown(int seconds);

  /// Disclosure banner shown in Web Preview builds where ads and billing are simulated
  ///
  /// In en, this message translates to:
  /// **'Web Preview · Simulated ads & demo billing (no real charges)'**
  String get webStagingDemoBanner;

  /// Snackbar confirmation after copying the anonymous Support ID
  ///
  /// In en, this message translates to:
  /// **'Support ID copied to clipboard.'**
  String get settingsCopiedSupportId;

  /// Action button to copy a legal document URL in Privacy Policy / Terms dialogs
  ///
  /// In en, this message translates to:
  /// **'Copy URL'**
  String get settingsCopyUrl;

  /// Honest error shown when server opt-out request fails
  ///
  /// In en, this message translates to:
  /// **'Could not update leaderboard privacy setting. Please check your connection and try again.'**
  String get settingsOptOutFailed;

  /// Honest error shown when server display name update fails
  ///
  /// In en, this message translates to:
  /// **'Could not update display name right now. Please check your connection and try again.'**
  String get settingsDisplayNameFailed;

  /// Confirmation dialog body explaining the consequence of restarting a run
  ///
  /// In en, this message translates to:
  /// **'Restarting will abandon your current board and start a fresh run from zero.'**
  String get pauseRestartConfirmBody;

  /// Confirmation dialog body explaining the consequence of quitting a run
  ///
  /// In en, this message translates to:
  /// **'Quitting will end your current run and return to Home. Any moves placed so far will be scored.'**
  String get pauseQuitConfirmBody;

  /// Note shown in Pause overlay explaining why Restart is disabled during a scored Daily Challenge run
  ///
  /// In en, this message translates to:
  /// **'Scored Daily Challenge allows 1 attempt per day and cannot be restarted.'**
  String get dailyScoredNoRestartNote;

  /// Honest notice shown when the player reaches the daily rewarded ad cap
  ///
  /// In en, this message translates to:
  /// **'Daily rewarded ad limit reached. Come back tomorrow!'**
  String get rewardedDailyCapReached;

  /// Disclosure card in Shop on Web Preview explaining simulated billing
  ///
  /// In en, this message translates to:
  /// **'Web Preview Mode: purchases are simulated for testing with no real payment. Real purchases require Google Play on Android.'**
  String get shopWebDemoNotice;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'id'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'id':
      return AppLocalizationsId();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
