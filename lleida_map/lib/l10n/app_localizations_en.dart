// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Lleida Cívica';

  @override
  String get navMap => 'Map';

  @override
  String get navFeed => 'Community';

  @override
  String get navProfile => 'Profile';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSystem => 'Device language';

  @override
  String get languageCa => 'Català';

  @override
  String get languageEs => 'Castellano';

  @override
  String get languageEn => 'English';

  @override
  String get feedTitle => 'Community';

  @override
  String get scopeExplore => 'Explore';

  @override
  String get scopeFollowing => 'Following';

  @override
  String get scopeNeighborhood => 'My neighbourhood';

  @override
  String get yourMonth => 'Your month';

  @override
  String get retry => 'Try again';

  @override
  String get feedError => 'Couldn\'t load the feed';

  @override
  String get emptyFollowing =>
      'You\'re not following anyone yet. Tap a neighbour\'s name to see their profile and follow them.';

  @override
  String get emptyFeed => 'Nothing here yet.';

  @override
  String get logAction => 'Log';

  @override
  String get logActionTitle => 'What did you do for Lleida today?';

  @override
  String get logRecycle => 'I recycled';

  @override
  String get logBus => 'I took the bus';

  @override
  String get logShareWeek => 'Share my week';

  @override
  String points(int count) {
    return '$count points';
  }

  @override
  String get levelName1 => 'New neighbour';

  @override
  String get levelName2 => 'Contributor';

  @override
  String get levelName3 => 'Neighbourhood guardian';

  @override
  String get levelName4 => 'Civic leader';

  @override
  String get levelName5 => 'Lleida legend';

  @override
  String get levelMax => 'You\'ve reached the top level';

  @override
  String pointsToNext(int points, String level) {
    return '$points points to become $level';
  }

  @override
  String levelLabel(int level) {
    return 'Level $level';
  }

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'day streak',
      one: 'day streak',
    );
    return '$_temp0';
  }

  @override
  String streakFreezeTooltip(int count) {
    return 'You have $count streak freeze this week';
  }

  @override
  String streakAtRisk(int days) {
    return 'Your $days-day streak ends today! Do something to keep it.';
  }

  @override
  String get challengeTitle => 'Daily challenge';

  @override
  String challengeConfirm(int goal) {
    return 'Confirm $goal reports';
  }

  @override
  String challengeRecycle(int goal) {
    return 'Recycle $goal times';
  }

  @override
  String challengeBus(int goal) {
    return 'Take $goal bus trips';
  }

  @override
  String challengeReport(int goal) {
    return 'Report $goal issues';
  }

  @override
  String challengeDone(int points) {
    return 'Challenge done! +$points points';
  }

  @override
  String challengeProgress(int progress, int goal, int points) {
    return '$progress/$goal · +$points points';
  }

  @override
  String get actionReport => 'Issue reported';

  @override
  String get actionConfirm => 'Issue confirmed';

  @override
  String get actionResolved => 'Issue resolved';

  @override
  String get actionRecycle => 'Recycling';

  @override
  String get actionBus => 'Bus trip';

  @override
  String get actionShareStats => 'Week shared';

  @override
  String rewardPoints(int points) {
    return '+$points points';
  }

  @override
  String rewardSurprise(int multiplier) {
    return 'Surprise bonus x$multiplier!';
  }

  @override
  String rewardStreak(int points) {
    return 'Streak +$points';
  }

  @override
  String rewardChallenge(int points) {
    return 'Daily challenge +$points';
  }

  @override
  String rewardLevelUp(String level) {
    return 'New level: $level!';
  }

  @override
  String get incidentContenidorPle => 'Full bin';

  @override
  String get incidentContenidorTrencat => 'Broken bin';

  @override
  String get incidentResidusFora => 'Rubbish outside the bin';

  @override
  String get incidentParadaMalmesa => 'Damaged shelter or bench';

  @override
  String get incidentParadaSenseInfo => 'Missing timetable info';

  @override
  String get incidentCalcada => 'Pothole in road or pavement';

  @override
  String get incidentEnllumenat => 'Broken street light';

  @override
  String get incidentAbocament => 'Illegal dumping';

  @override
  String get incidentAltres => 'Other';

  @override
  String get statusOpen => 'Open';

  @override
  String get statusResolved => 'Resolved';

  @override
  String get viewOnMap => 'View on map';

  @override
  String get profileNeighbour => 'Residents';

  @override
  String get profileYouth => 'Young people';

  @override
  String get profileShopkeeper => 'Shops';

  @override
  String get profileNightWoman => 'Woman walking at night';

  @override
  String get profileElderly => 'Elderly and reduced mobility';

  @override
  String get perspectivesTitle => 'How it affects each person';

  @override
  String get perspectivesTapToSee => 'Tap to see';

  @override
  String get perspectivesUnavailable =>
      'They can\'t be loaded right now. Try again later.';

  @override
  String perspectivesHarms(int neg, int total) {
    return 'Harms $neg of $total profiles';
  }

  @override
  String perspectivesMixed(int neg, int pos) {
    return 'Harms $neg profiles and helps $pos';
  }

  @override
  String get like => 'Thanks';

  @override
  String get confirmAction => 'I\'ve seen it too';

  @override
  String get confirmed => 'Confirmed';

  @override
  String confirmations(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neighbours confirmed it',
      one: '1 neighbour confirmed it',
      zero: 'No one has confirmed it yet',
    );
    return '$_temp0';
  }

  @override
  String commentsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count comments',
      one: '1 comment',
      zero: 'Comment',
    );
    return '$_temp0';
  }

  @override
  String get achievementLabel => 'Achievement';

  @override
  String get sharedWeek => 'shared their week';

  @override
  String get sharedWrap => 'shared their month';

  @override
  String get timeNow => 'now';

  @override
  String timeMinutes(int n) {
    return '$n min ago';
  }

  @override
  String timeHours(int n) {
    return '$n h ago';
  }

  @override
  String get timeYesterday => 'yesterday';

  @override
  String timeDays(int n) {
    return '$n days ago';
  }

  @override
  String get statsThisWeek => 'This week';

  @override
  String get statsBusTrips => 'bus trips';

  @override
  String get statsRecycledKg => 'kg recycled';

  @override
  String get statsCo2 => 'kg CO₂ saved';

  @override
  String get statsReports => 'reports';

  @override
  String get statsResolved => 'resolved';

  @override
  String get shareWeekTitle => 'Share your week';

  @override
  String get shareWeekSubtitle =>
      'Let your neighbourhood see everything you\'ve done.';

  @override
  String get shareCommentHint => 'Add a comment (optional)';

  @override
  String get publishToFeed => 'Post to feed';

  @override
  String get published => 'Posted';

  @override
  String get publishedToast => 'Posted to your neighbourhood feed';

  @override
  String get commentsTitle => 'Comments';

  @override
  String get commentHint => 'Write a comment...';

  @override
  String get noComments => 'No comments yet. Be the first!';

  @override
  String get send => 'Send';

  @override
  String get barriLeagueTitle => 'Neighbourhood league';

  @override
  String barriLeagueSubtitle(String barri) {
    return 'Every action you take counts for $barri';
  }

  @override
  String neighboursCount(int count) {
    return '$count neighbours';
  }

  @override
  String topNeighboursTitle(String barri) {
    return '$barri ranking';
  }

  @override
  String beatNext(int points, String name) {
    return '$points points to overtake $name';
  }

  @override
  String get youAreFirst => 'You\'re number 1 in the neighbourhood!';

  @override
  String get you => 'You';

  @override
  String get follow => 'Follow';

  @override
  String get followingButton => 'Following';

  @override
  String get followers => 'followers';

  @override
  String get followingCount => 'following';

  @override
  String get reportsLabel => 'reports';

  @override
  String get myActivity => 'My week';

  @override
  String get openWrap => 'See your month in review';

  @override
  String get postsTitle => 'Posts';

  @override
  String get noPosts => 'No posts yet.';

  @override
  String wrapMyMonth(String month) {
    return 'My $month in Lleida';
  }

  @override
  String wrapTopLine(int percent, String barri, String co2) {
    return 'Top $percent% in $barri · $co2 kg of CO₂ saved';
  }

  @override
  String wrapIntroKicker(String month) {
    return 'Your $month';
  }

  @override
  String get wrapIntroCaption =>
      'See everything you did for your neighbourhood this month.';

  @override
  String get wrapBusKicker => 'You left the car at home';

  @override
  String wrapBusBig(int count) {
    return '$count trips';
  }

  @override
  String wrapBusCaption(String stop) {
    return 'Your favourite stop: $stop';
  }

  @override
  String get wrapRecycleKicker => 'You recycled';

  @override
  String wrapRecycleCaption(String co2) {
    return 'Between the bus and recycling, $co2 kg of CO₂ never reached the air.';
  }

  @override
  String get wrapReportsKicker => 'You saw what others missed';

  @override
  String wrapReportsBig(int count) {
    return '$count reports';
  }

  @override
  String wrapReportsCaption(int resolved, String category) {
    return '$resolved are already fixed. Your most reported: $category.';
  }

  @override
  String get wrapKudosKicker => 'Your neighbours gave you';

  @override
  String wrapKudosBig(int count) {
    return '$count thanks';
  }

  @override
  String wrapKudosCaption(int days) {
    return 'And you kept a $days-day streak.';
  }

  @override
  String wrapRankKicker(String barri) {
    return 'In $barri you\'re in the';
  }

  @override
  String wrapRankBig(int percent) {
    return 'Top $percent%';
  }

  @override
  String get wrapRankCaption =>
      'of the most active neighbours. You make the neighbourhood.';

  @override
  String get wrapFinalKicker => 'This month you were...';

  @override
  String get wrapShare => 'Share to feed';

  @override
  String get wrapStatBus => 'Bus trips';

  @override
  String get wrapStatRecycled => 'Kg recycled';

  @override
  String get wrapStatResolved => 'Reports resolved';

  @override
  String wrapStatRank(String barri) {
    return 'Ranking in $barri';
  }

  @override
  String wrapFooter(String month) {
    return 'Lleida Cívica · $month';
  }

  @override
  String get logReportIncident => 'Report an issue';

  @override
  String get logReportIncidentSubtitle => 'On the street, where you are now';

  @override
  String get reportLocating => 'Finding your location…';

  @override
  String get reportNoLocation =>
      'Could not get your location. Turn it on to report.';

  @override
  String get reportSaved => 'Issue reported. Thank you!';

  @override
  String get reportFailed => 'Could not save the issue';

  @override
  String get commentEdit => 'Edit';

  @override
  String get commentDelete => 'Delete';

  @override
  String get commentEdited => 'edited';

  @override
  String get commentDeleted => 'Comment deleted';

  @override
  String get commentDeleteConfirm => 'Delete this comment?';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get rankingCity => 'Lleida';

  @override
  String get rankingBarri => 'My area';

  @override
  String get rankingLeague => 'Areas';

  @override
  String beatNextCity(int points, String name) {
    return '$points points to overtake $name in Lleida';
  }

  @override
  String get youAreFirstCity => 'You\'re number 1 in Lleida!';

  @override
  String get competitiveMode => 'Competition mode';

  @override
  String get competitiveModeSubtitle =>
      'Individual ranking and alerts when someone overtakes you. Turn it off to see only the neighbourhood league.';

  @override
  String rankCity(int position) {
    return '#$position in Lleida';
  }

  @override
  String rankBarri(int position, String barri) {
    return '#$position in $barri';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String greeting(String name) {
    return 'Hi, $name';
  }

  @override
  String get ticketReceived => 'Received';

  @override
  String get ticketInProgress => 'In progress';

  @override
  String get ticketResolved => 'Resolved';

  @override
  String get officialReply => 'Official reply';

  @override
  String get officialBadge => 'Official';

  @override
  String get pinned => 'Pinned';

  @override
  String get actionWalk => 'Walk 2,000 steps';

  @override
  String get stepsTitle => 'Today\'s steps';

  @override
  String stepsGoal(String goal) {
    return 'Next goal: $goal';
  }

  @override
  String stepsCount(String count) {
    return '$count steps';
  }

  @override
  String get stepsSavedIntro =>
      'Had you made this trip by car, you would have spent:';

  @override
  String stepsMonth(String count) {
    return 'This month: $count steps';
  }

  @override
  String get stepsKm => 'walked';

  @override
  String get stepsCo2 => 'CO₂ saved';

  @override
  String get stepsEuros => 'on petrol';

  @override
  String get stepsNoPermission =>
      'Allow physical activity access to count your steps.';

  @override
  String get actionShop => 'Local shop purchase';

  @override
  String get logShop => 'I bought at a local shop';

  @override
  String get logQrSubtitle => 'Scan the QR and earn double points';

  @override
  String get qrTitleBus => 'Verify your trip';

  @override
  String get qrTitleShop => 'Verify your purchase';

  @override
  String get qrHintBus => 'Scan the QR at the stop or on the bus';

  @override
  String get qrHintShop => 'Scan the QR on the shop counter';

  @override
  String qrDoublePoints(int double, int base) {
    return 'With the QR you earn $double points instead of $base.';
  }

  @override
  String get qrSimulate => 'Simulate scan (demo)';

  @override
  String qrSkip(int points) {
    return 'Log without QR (+$points)';
  }

  @override
  String get qrNoCamera =>
      'The camera can\'t be opened. Allow access or use the simulation.';

  @override
  String get qrWrongCode => 'This QR doesn\'t match this action.';

  @override
  String qrVerifiedAt(String place) {
    return 'Verified at $place';
  }

  @override
  String rewardVerified(int points) {
    return 'Verified with QR +$points';
  }

  @override
  String get rewardsTitle => 'Neighbourhood rewards';

  @override
  String rewardsOpen(int points) {
    return 'Redeem points at local shops ($points)';
  }

  @override
  String rewardsBalance(int points) {
    return '$points points';
  }

  @override
  String get rewardsSubtitle => 'to spend at shops in Lleida';

  @override
  String get rewardsMine => 'My vouchers';

  @override
  String get rewardsAvailable => 'Available rewards';

  @override
  String rewardCost(int points) {
    return '$points pts';
  }

  @override
  String rewardMissing(int points) {
    return 'You need $points more points';
  }

  @override
  String get rewardRedeem => 'Redeem';

  @override
  String rewardConfirmTitle(int points) {
    return 'Spend $points points?';
  }

  @override
  String rewardConfirmBody(int points) {
    return 'You\'ll have $points points left. Your level won\'t drop.';
  }

  @override
  String get voucherHint => 'Show this code at the shop so they can scan it.';

  @override
  String voucherExpires(String date) {
    return 'Valid until $date';
  }

  @override
  String get adminMode => 'City Hall mode (demo)';

  @override
  String get adminModeSubtitle =>
      'Answer reports the way the council team would.';

  @override
  String get adminOpen => 'Open the City Hall panel';

  @override
  String get adminTitle => 'City Hall panel';

  @override
  String get adminEmpty => 'No reports at this stage.';

  @override
  String get adminRespond => 'Reply';

  @override
  String adminSupports(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count supports',
      one: '1 support',
    );
    return '$_temp0';
  }

  @override
  String get adminRespondTitle => 'Official reply';

  @override
  String get adminMessageHint => 'Write the message for the resident';

  @override
  String get adminPublish => 'Publish reply';

  @override
  String get adminTemplateReceived =>
      'We\'ve received the report. We\'ll review it within 48 hours.';

  @override
  String get adminTemplateProgress1 => 'A crew will go this week.';

  @override
  String get adminTemplateProgress2 =>
      'We\'ve passed it to the cleaning service.';

  @override
  String get adminTemplateResolved1 =>
      'It\'s fixed. Thanks for letting us know!';

  @override
  String get adminTemplateResolved2 => 'Solved. If it happens again, tell us.';

  @override
  String get logScanQr => 'Scan a QR code';

  @override
  String get logScanQrSubtitle => 'Bus stop or local shop: double points';

  @override
  String get qrReaderTitle => 'QR reader';

  @override
  String get qrReaderHint => 'Scan the QR code at a bus stop or shop';

  @override
  String get qrReaderPoints =>
      'We\'ll tell whether it\'s a bus or a shop and give you double points.';

  @override
  String qrGeoNote(int max) {
    return 'So a photo of the code won\'t work, we check you\'re within $max m.';
  }

  @override
  String get qrLocating => 'Checking you\'re there…';

  @override
  String qrTooFar(int distance, int max) {
    return 'You\'re $distance m from the code. You need to be within $max m.';
  }

  @override
  String get qrNoLocation =>
      'We can\'t tell where you are. Turn on location to validate the code.';

  @override
  String qrAlreadyUsed(String place) {
    return 'You validated $place recently. Try again later.';
  }

  @override
  String qrIsVoucher(String code) {
    return 'That\'s a reward voucher ($code). The shop scans it.';
  }

  @override
  String get adminTabReports => 'Reports';

  @override
  String get adminTabBarris => 'Neighbourhoods';

  @override
  String get adminFlowsTitle => 'Who reports where';

  @override
  String get adminFlowsSubtitle =>
      'Each line goes from where the reporter lives to where they reported. Thicker means more reports. The circle is the area\'s total.';

  @override
  String get adminFlowsTapHint =>
      'Tap an area to see where its residents move around.';

  @override
  String adminFlowsFrom(String barri) {
    return 'Outside their area, $barri residents report in:';
  }

  @override
  String adminLocalShare(int pct) {
    return '$pct% of their reports are in their own area';
  }

  @override
  String get adminMatrixTitle => 'Cross table';

  @override
  String get adminMatrixHint =>
      'Rows: where the reporter lives. Columns: where they report. The diagonal is their own area.';

  @override
  String get adminLowTitle => 'Where to boost';

  @override
  String get adminLowSubtitle =>
      'Areas with the fewest reports. More rewards or daily challenges can get people going.';

  @override
  String adminReportsIn(int count) {
    return '$count reports';
  }

  @override
  String get adminAddReward => 'More rewards';

  @override
  String get adminAddChallenge => 'Daily challenge';

  @override
  String adminBoosted(String barri) {
    return 'Done: $barri will get more rewards and challenges';
  }

  @override
  String get adminDemoData =>
      'Current reports, by the neighbourhood of the person who reported them.';

  @override
  String get officialProofPhoto => 'Proof it\'s fixed';

  @override
  String get adminProofTitle => 'Proof photo (required)';

  @override
  String get adminProofHint =>
      'To mark it fixed, take a photo of how it looks now. It will show in the feed.';

  @override
  String get adminProofCamera => 'Take a photo';

  @override
  String get adminProofGallery => 'Gallery';

  @override
  String get adminProofRemove => 'Remove photo';

  @override
  String get adminPhotoError => 'Couldn\'t get the photo';

  @override
  String challengeWalk(int goal) {
    return 'Walk $goal stretches of 2,000 steps';
  }

  @override
  String challengeShop(int goal) {
    return 'Buy at a local shop $goal times';
  }

  @override
  String get challengeShare => 'Share your week';

  @override
  String get perspectivesAiHint => 'AI-generated';

  @override
  String get qrNoCameraNoDemo =>
      'The camera can\'t be opened. Allow access to scan the QR code.';

  @override
  String get voucherUsed => 'Already used';

  @override
  String get voucherExpired => 'Expired';

  @override
  String get signIn => 'Sign in';

  @override
  String get signOut => 'Sign out';

  @override
  String signedInAs(String username) {
    return 'Signed in as @$username';
  }

  @override
  String get loginRequired => 'Sign in to do this';

  @override
  String get loginUnavailable =>
      'Sign-in isn\'t set up in this version of the app';

  @override
  String get signInFailed => 'Couldn\'t sign in. Please try again.';

  @override
  String get guestName => 'neighbour';

  @override
  String get signedOutTitle => 'Join the community';

  @override
  String get signedOutBody =>
      'Sign in to report problems, support them, comment, follow your neighbours and earn points. Without an account, you can still browse the map and the feed.';

  @override
  String get onboardingTitle => 'Welcome!';

  @override
  String get onboardingSubtitle => 'Choose how your neighbours will see you.';

  @override
  String get onboardingUsername => 'Username';

  @override
  String get onboardingUsernameHelp =>
      '3 to 30 characters: letters, numbers, _ and .';

  @override
  String get onboardingUsernameInvalid =>
      'Only letters without accents, numbers, _ and . (3 to 30)';

  @override
  String get onboardingUsernameTaken => 'That username is already taken';

  @override
  String get onboardingDisplayName => 'Name (optional)';

  @override
  String get onboardingNeighborhood => 'Your neighbourhood';

  @override
  String get onboardingNeighborhoodHelp =>
      'To see what\'s happening near you and count towards your neighbourhood\'s ranking';

  @override
  String get onboardingNeighborhoodNone => 'I\'d rather not say';

  @override
  String get onboardingStart => 'Get started';

  @override
  String get onboardingFailed =>
      'Couldn\'t save your profile. Please try again.';

  @override
  String get actionFailed => 'Couldn\'t save. Please try again.';

  @override
  String get mapVoteSeen => 'Thanks! You confirmed you\'ve seen it';

  @override
  String get mapVoteNotSeen => 'You said you haven\'t seen it';

  @override
  String get mapVoteRemoved => 'You removed your vote';

  @override
  String mapSaveFailed(String error) {
    return 'Couldn\'t save: $error';
  }

  @override
  String mapDeleteFailed(String error) {
    return 'Couldn\'t delete: $error';
  }

  @override
  String get mapDeleteTitle => 'Delete this report?';

  @override
  String mapDeleteHasVotes(int support, int against) {
    return 'Other people have voted on it ($support for, $against against).';
  }

  @override
  String get mapDeleteCannotUndo => 'This can\'t be undone.';

  @override
  String get mapDelete => 'Delete';

  @override
  String get mapIncidentDeleted => 'Report deleted';

  @override
  String get mapIncidentsLoadFailed => 'Couldn\'t load the reports';

  @override
  String get mapLocationServiceOff => 'Location is turned off on this device';

  @override
  String get mapLocationDeniedForever => 'Location permission denied';

  @override
  String get mapLocationNeeded => 'Location permission is needed';

  @override
  String get mapSettings => 'Settings';

  @override
  String get mapLocating => 'Finding your location… try again in a few seconds';

  @override
  String get mapAddContainer => 'Add a container';

  @override
  String get mapAddContainerHere => 'Add a container here';

  @override
  String get mapReportIncident => 'Report a problem';

  @override
  String get mapReportIncidentHere => 'Report a problem here';

  @override
  String get mapAtYourLocation => 'At your location';

  @override
  String get mapAtChosenPoint => 'At the point you chose on the map';

  @override
  String get mapAlreadyReportedSeen =>
      'It\'s already reported. Have you seen it too?';

  @override
  String get mapAlreadyReported => 'This problem is already reported. Thanks!';

  @override
  String get mapIncidentReported => 'Problem reported. Thanks!';

  @override
  String get mapContainerDuplicate =>
      'There\'s already a container of this type within 10 m';

  @override
  String get mapContainerAdded =>
      'Container added. Thanks! It\'s waiting to be checked.';

  @override
  String get mapCenterLleida => 'Centre on Lleida';

  @override
  String get mapLayers => 'Layers';

  @override
  String get mapLegend => 'Legend';

  @override
  String get mapLoadError => 'Couldn\'t load the data';

  @override
  String get mapAddButton => 'Add a container or a problem';

  @override
  String get mapMyLocation => 'My location';

  @override
  String get mapHoursSaved =>
      'Thanks! Opening hours saved. They\'re waiting to be checked.';

  @override
  String mapHours(String hours) {
    return 'Opening hours: $hours';
  }

  @override
  String get mapHoursUnavailable => 'Opening hours not available';

  @override
  String get mapHoursByCitizen =>
      'Opening hours added by a resident · waiting to be checked';

  @override
  String get mapAddHours => 'Add opening hours';

  @override
  String get mapFixHours => 'Fix opening hours';

  @override
  String mapMobileHours(String hours, int year) {
    return 'One day a month, $hours ($year calendar)';
  }

  @override
  String mapMemberOf(String association) {
    return 'Member of: $association';
  }

  @override
  String get mapAddedByCitizen => 'Added by a resident · waiting to be checked';

  @override
  String mapAccepts(String fractions) {
    return 'Takes: $fractions';
  }

  @override
  String get mapApproximateLocation => 'Approximate location';

  @override
  String mapPhone(String phone) {
    return 'Phone: $phone';
  }

  @override
  String mapSource(String source) {
    return 'Source: $source';
  }

  @override
  String mapLines(String lines) {
    return 'Lines: $lines';
  }

  @override
  String mapOperator(String operator) {
    return 'Operator: $operator';
  }

  @override
  String mapOpenIncidents(int count) {
    return 'Open problems ($count)';
  }

  @override
  String get mapOnlyMembers => 'Only member shops';

  @override
  String get mapNoMembersList => 'No member list has been loaded yet';

  @override
  String mapMembersOf(String associations) {
    return 'Members of: $associations';
  }

  @override
  String get mapIncidents => 'Problems';

  @override
  String mapOpenCount(int count) {
    return '$count open';
  }

  @override
  String mapNextDates(int year, String dates) {
    return 'Next dates $year: $dates';
  }

  @override
  String mobileNoMoreVisits(int year) {
    return 'No more visits in the $year calendar';
  }

  @override
  String mobileHereNow(String end) {
    return 'It\'s here now, until $end';
  }

  @override
  String mobileToday(String hours) {
    return 'Today $hours';
  }

  @override
  String mobileTomorrow(String hours) {
    return 'Tomorrow $hours';
  }

  @override
  String mobileNextVisit(String date, String hours) {
    return 'Next visit: $date, $hours';
  }

  @override
  String mobileHoursRange(String start, String end) {
    return '$start–$end';
  }

  @override
  String hoursOpenNow(String time) {
    return 'Open now · closes at $time';
  }

  @override
  String hoursClosedOpens(String when, String time) {
    return 'Closed · opens $when at $time';
  }

  @override
  String get hoursClosed => 'Closed';

  @override
  String get hoursToday => 'today';

  @override
  String get hoursTomorrow => 'tomorrow';

  @override
  String get hoursOpen24 => 'Open 24 hours';

  @override
  String get hoursDaysShort => 'Mon,Tue,Wed,Thu,Fri,Sat,Sun';

  @override
  String get incidentMine => 'Yours';

  @override
  String get incidentExample => 'Example';

  @override
  String get incidentStatusOpen => 'open';

  @override
  String get incidentStatusInProgress => 'in progress';

  @override
  String get incidentStatusResolved => 'fixed';

  @override
  String incidentPeopleSeen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people have seen it',
      one: '1 person has seen it',
    );
    return '$_temp0';
  }

  @override
  String incidentPeopleNotSeen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people haven\'t seen it',
      one: '1 person hasn\'t seen it',
    );
    return '$_temp0';
  }

  @override
  String get incidentSeen => 'Yes, I\'ve seen it';

  @override
  String get incidentNotSeen => 'No, I haven\'t seen it';

  @override
  String get hoursEditorOpensAt => 'Opens at';

  @override
  String get hoursEditorClosesAt => 'Closes at';

  @override
  String get hoursEditorCloseAfterOpen =>
      'The closing time has to be after the opening time';

  @override
  String get hoursEditorPickOneDay => 'Mark at least one open day';

  @override
  String get hoursEditorTitle => 'Opening hours';

  @override
  String get hoursEditorHint =>
      'Tap a time slot to change it. The hours will be checked before they\'re confirmed.';

  @override
  String get hoursEditorCopyMonday => 'Copy Monday to every weekday';

  @override
  String get hoursEditorSave => 'Save opening hours';

  @override
  String get hoursEditorAddSlot => 'Add a time slot';

  @override
  String get reportPhotoError => 'Couldn\'t get the photo';

  @override
  String get reportAtCurrentLocation => 'At your current location';

  @override
  String get reportDescription => 'Description';

  @override
  String get reportDescriptionOptional => 'Description (optional)';

  @override
  String get reportRemovePhoto => 'Remove photo';

  @override
  String get reportTakePhoto => 'Take a photo';

  @override
  String get reportGallery => 'Gallery';

  @override
  String get containerSavedAtPoint =>
      'It will be saved at the point you chose on the map.';

  @override
  String get containerSavedAtLocation =>
      'It will be saved at your current location.';

  @override
  String get containerIslandHint =>
      'If it\'s a group of containers, tick every type.';

  @override
  String get containerNotes => 'Directions (optional)';

  @override
  String get containerNotesHint => 'E.g. opposite number 12';

  @override
  String get containerAdd => 'Add';

  @override
  String get legendIntro =>
      'From far away, nearby points are grouped in a bubble with a number. Tap one to see its details. You can hide types of points with the layers button.';

  @override
  String get legendPoints => 'Map points';

  @override
  String get legendMarks => 'Marks';

  @override
  String get legendCluster =>
      'A group of nearby points: the number says how many. Tap it or zoom in to split them';

  @override
  String get legendUserAdded =>
      'Gold border: container added by a resident, waiting to be checked';

  @override
  String get legendIncidentCount => 'Red number: open problems at that point';

  @override
  String get legendStreetIncident =>
      'Orange square: a problem in the street. The icon shows the type (pothole, street light, dumping…)';

  @override
  String get legendYou => 'Your location';

  @override
  String get legendBusStop => 'Bus stop';

  @override
  String get legendFood =>
      'Local food shops: bakeries, greengrocers, butchers…';

  @override
  String get legendClothes => 'Local clothes, shoes and accessories shops';

  @override
  String get legendElectro => 'Local appliance, electronics and phone shops';

  @override
  String get legendBeauty =>
      'Hairdressers, beauty, perfume and household shops';

  @override
  String get legendOtherShops =>
      'Other local shops (hardware stores, florists…)';

  @override
  String get legendEnvasos =>
      'Yellow container: plastic packaging, cans and cartons';

  @override
  String get legendPaper => 'Blue container: paper and cardboard';

  @override
  String get legendVidre => 'Green container: glass';

  @override
  String get legendOrganica => 'Brown container: food waste';

  @override
  String get legendRebuig => 'Grey container: general waste';

  @override
  String get legendIlla => 'Group of containers: several types together';

  @override
  String get legendDeixalleria => 'Recycling centre, with opening hours';

  @override
  String get legendDeixalleriaMobil =>
      'Mobile recycling centre stop (one day a month)';

  @override
  String get legendAltres =>
      'Other recycling points (clothes, oil, batteries…)';

  @override
  String get cameraNotFound => 'No camera found';

  @override
  String get cameraPermission =>
      'Camera permission is needed. Turn it on in the browser\'s address bar.';

  @override
  String cameraOpenFailedCode(String code) {
    return 'Couldn\'t open the camera ($code)';
  }

  @override
  String get cameraOpenFailed => 'Couldn\'t open the camera';

  @override
  String get cameraCaptureFailed => 'Couldn\'t take the photo';

  @override
  String get cameraTitle => 'Take a photo';

  @override
  String get cameraShutter => 'Take the photo';

  @override
  String get layerBusStop => 'Bus stops';

  @override
  String get layerFood => 'Food';

  @override
  String get layerClothes => 'Clothes and accessories';

  @override
  String get layerElectro => 'Appliances and electronics';

  @override
  String get layerBeauty => 'Beauty';

  @override
  String get layerOtherShops => 'Other shops';

  @override
  String get layerEnvasos => 'Packaging';

  @override
  String get layerPaper => 'Paper';

  @override
  String get layerVidre => 'Glass';

  @override
  String get layerOrganica => 'Food waste';

  @override
  String get layerRebuig => 'General waste';

  @override
  String get layerIlla => 'Group of containers';

  @override
  String get layerDeixalleria => 'Recycling centre';

  @override
  String get layerDeixalleriaMobil => 'Mobile recycling centre';

  @override
  String get layerAltres => 'Other';

  @override
  String get mapPoisLoadFailed => 'Couldn\'t load the map points';

  @override
  String get apiErrorOffline => 'Can\'t reach the server';

  @override
  String get apiErrorSignIn => 'You need to sign in';

  @override
  String get apiErrorOnboarding => 'Choose a username first';

  @override
  String get apiErrorForbidden => 'You\'re not allowed to do this';

  @override
  String get apiErrorRewardGone => 'This reward is no longer available';

  @override
  String get apiErrorVoucherMissing => 'This voucher doesn\'t exist';

  @override
  String get apiErrorUserMissing => 'This user doesn\'t exist';

  @override
  String get apiErrorCommentGone => 'This comment no longer exists';

  @override
  String get apiErrorShareGone => 'This post no longer exists';

  @override
  String get apiErrorPoiGone => 'This container no longer exists';

  @override
  String get apiErrorGone => 'It no longer exists';

  @override
  String get apiErrorUsernameTaken => 'That username is already taken';

  @override
  String get apiErrorNotEnoughPoints => 'You don\'t have enough points';

  @override
  String get apiErrorVoucherUsed => 'This voucher has already been used';

  @override
  String get apiErrorVoucherExpired => 'This voucher has expired';

  @override
  String get apiErrorPoiExists => 'This container has already been added';

  @override
  String get apiErrorConflict => 'Something clashed. Please try again';

  @override
  String get apiErrorPhotoTooLarge => 'The photo is too large (10 MB max)';

  @override
  String get apiErrorPhotoFormat =>
      'Photo format not supported (JPEG, PNG or WebP)';

  @override
  String get apiErrorOwnReport => 'You can\'t vote on your own report';

  @override
  String get apiErrorTooManyPhotos => 'Too many photos (6 max)';

  @override
  String get apiErrorAutomatic =>
      'The app already gives you these points automatically';

  @override
  String get apiErrorInvalidQr => 'This QR code isn\'t valid';

  @override
  String get apiErrorQrRequired => 'You need to scan the shop\'s QR code';

  @override
  String get apiErrorNeighborhood =>
      'Choose your neighbourhood in your profile first';

  @override
  String get apiErrorFollowYourself => 'You can\'t follow yourself';

  @override
  String get apiErrorUsernameRequired => 'A username is required';

  @override
  String get apiErrorOutsideLleida => 'It has to be within the city of Lleida';

  @override
  String get apiErrorInvalid => 'Some of the data isn\'t valid';

  @override
  String get apiErrorDailyLimit =>
      'You\'ve reached today\'s limit for this action';

  @override
  String get apiErrorPlaceRecent =>
      'You used this QR code recently. Try again later';

  @override
  String get apiErrorTooManyTries =>
      'Too many attempts in a row. Wait a moment';

  @override
  String get apiErrorAuthDown => 'Sign-in isn\'t responding. Please try again';

  @override
  String apiErrorServer(int status) {
    return 'Server error ($status)';
  }

  @override
  String get apiErrorNoSpeech =>
      'Nothing was heard. Try again closer to the microphone';

  @override
  String get apiErrorAudioTooLarge => 'The voice note is too long';

  @override
  String get apiErrorDictationUnavailable =>
      'Voice dictation isn\'t available right now';

  @override
  String get apiErrorTranscriptionFailed =>
      'Couldn\'t transcribe it. Please try again';

  @override
  String get dictateTooltip => 'Dictate the description';

  @override
  String get dictateHint => 'Dictate it by voice';

  @override
  String get dictateStop => 'Stop and transcribe';

  @override
  String dictateRecording(String time) {
    return 'Recording… $time · tap ■ when you\'re done';
  }

  @override
  String get dictateTranscribing => 'Transcribing…';

  @override
  String get dictateNoPermission => 'Microphone permission is needed';

  @override
  String get dictateMicFailed => 'Couldn\'t open the microphone';

  @override
  String get dictateTooShort =>
      'The note is too short. Keep the microphone open while you speak';

  @override
  String get dictateFailed => 'Couldn\'t transcribe it. Please try again';
}
