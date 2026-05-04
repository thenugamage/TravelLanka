import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

class AppLocalizations {
  final Locale locale;
  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const delegate = _AppLocalizationsDelegate();

  static final localizationsDelegates = <LocalizationsDelegate>[
    const _AppLocalizationsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  static const supportedLocales = [
    Locale('en'),
    Locale('si'),
    Locale('ta'),
  ];

  String _t(String key) =>
      _strings[locale.languageCode]?[key] ?? _strings['en']![key] ?? key;

  // ── Common ──────────────────────────────────────────────────────────────────
  String get appName       => _t('appName');
  String get retry         => _t('retry');
  String get cancel        => _t('cancel');
  String get save          => _t('save');
  String get loading       => _t('loading');
  String get error         => _t('error');
  String get signOut       => _t('signOut');
  String get close         => _t('close');
  String get search        => _t('search');
  String get update        => _t('update');
  String get delete        => _t('delete');
  String get notSet        => _t('notSet');

  // ── Home ────────────────────────────────────────────────────────────────────
  String get welcomeBack      => _t('welcomeBack');
  String get homeSubtitle     => _t('homeSubtitle');
  String get yourLocation     => _t('yourLocation');
  String get locationUnknown  => _t('locationUnknown');
  String get detect           => _t('detect');
  String get detecting        => _t('detecting');
  String get nearby           => _t('nearby');
  String get planADayOut      => _t('planADayOut');
  String get planDayOutDesc   => _t('planDayOutDesc');
  String get smartDayPlanner  => _t('smartDayPlanner');
  String get smartPlannerDesc => _t('smartPlannerDesc');
  String get quickActions     => _t('quickActions');
  String get planTrip         => _t('planTrip');
  String get aiChat           => _t('aiChat');
  String get savedLabel       => _t('savedLabel');
  String get explore          => _t('explore');
  String get weatherLabel     => _t('weatherLabel');
  String get routeCalc        => _t('routeCalc');

  // ── Auth ────────────────────────────────────────────────────────────────────
  String get signIn              => _t('signIn');
  String get signUp              => _t('signUp');
  String get emailHint           => _t('emailHint');
  String get passwordHint        => _t('passwordHint');
  String get fullName            => _t('fullName');
  String get continueWithGoogle  => _t('continueWithGoogle');
  String get alreadyHaveAccount  => _t('alreadyHaveAccount');
  String get dontHaveAccount     => _t('dontHaveAccount');
  String get register            => _t('register');
  String get tagline             => _t('tagline');
  String get back                => _t('back');

  // ── Profile ─────────────────────────────────────────────────────────────────
  String get profile              => _t('profile');
  String get account              => _t('account');
  String get appearance           => _t('appearance');
  String get stats                => _t('stats');
  String get dangerZone           => _t('dangerZone');
  String get displayName          => _t('displayName');
  String get emailLabel           => _t('emailLabel');
  String get passwordLabel        => _t('passwordLabel');
  String get signInMethod         => _t('signInMethod');
  String get theme                => _t('theme');
  String get darkMode             => _t('darkMode');
  String get lightMode            => _t('lightMode');
  String get savedTripsLabel      => _t('savedTripsLabel');
  String get deleteAccount        => _t('deleteAccount');
  String get deleteAccountTitle   => _t('deleteAccountTitle');
  String get deleteAccountConfirm => _t('deleteAccountConfirm');
  String get language             => _t('language');
  String get appLanguage          => _t('appLanguage');
  String get langEn               => _t('langEn');
  String get langSi               => _t('langSi');
  String get langTa               => _t('langTa');

  // ── Plan Trip ────────────────────────────────────────────────────────────────
  String get planTripTitle        => _t('planTripTitle');
  String get destination          => _t('destination');
  String get startLocation        => _t('startLocation');
  String get travelers            => _t('travelers');
  String get travelDays           => _t('travelDays');
  String get generateItinerary    => _t('generateItinerary');

  // ── Chat ────────────────────────────────────────────────────────────────────
  String get aiChatTitle  => _t('aiChatTitle');
  String get chatHint     => _t('chatHint');

  // ── Weather ─────────────────────────────────────────────────────────────────
  String get getWeather        => _t('getWeather');
  String get feelsLike         => _t('feelsLike');
  String get humidity          => _t('humidity');
  String get windSpeed         => _t('windSpeed');
  String get outdoorFriendly   => _t('outdoorFriendly');
  String get indoorRecommended => _t('indoorRecommended');

  // ── Nearby ──────────────────────────────────────────────────────────────────
  String get nearbyTitle  => _t('nearbyTitle');
  String get attractions  => _t('attractions');
  String get restaurants  => _t('restaurants');
  String get hotels       => _t('hotels');

  // ── Smart Planner ────────────────────────────────────────────────────────────
  String get buildMyPlan    => _t('buildMyPlan');
  String get placesToVisit  => _t('placesToVisit');
  String get whereToEat     => _t('whereToEat');
  String get calculateRoute => _t('calculateRoute');

  // ── Distance Calculator ──────────────────────────────────────────────────────
  String get routeCalcTitle    => _t('routeCalcTitle');
  String get stops             => _t('stops');
  String get addStop           => _t('addStop');
  String get transportMode     => _t('transportMode');
  String get driving           => _t('driving');
  String get walking           => _t('walking');
  String get cycling           => _t('cycling');
  String get transit           => _t('transit');
  String get calculateRouteBtn => _t('calculateRouteBtn');
  String get routeSummary      => _t('routeSummary');
  String get totalDistance     => _t('totalDistance');
  String get totalDuration     => _t('totalDuration');
  String get legBreakdown      => _t('legBreakdown');

  // ── Travel Preferences ───────────────────────────────────────────────────────
  String get travelPreferences   => _t('travelPreferences');
  String get defaults_           => _t('defaults_');
  String get travelStyle         => _t('travelStyle');
  String get tripDuration        => _t('tripDuration');
  String get budgetLkr           => _t('budgetLkr');
  String get groupSize           => _t('groupSize');
  String get travelPace          => _t('travelPace');
  String get accommodation       => _t('accommodation');
  String get returnToStart       => _t('returnToStart');
  String get interests           => _t('interests');
  String get foodPreferences     => _t('foodPreferences');
  String get transportPreferences => _t('transportPreferences');

  // ── Explore / Saved Trips ────────────────────────────────────────────────────
  String get exploreTitle   => _t('exploreTitle');
  String get savedTripsTitle => _t('savedTripsTitle');
  String get noSavedTrips   => _t('noSavedTrips');

  // ── General ──────────────────────────────────────────────────────────────────
  String get day          => _t('day');
  String get hotel        => _t('hotel');
  String get morning      => _t('morning');
  String get afternoon    => _t('afternoon');
  String get evening      => _t('evening');
  String get getDirections => _t('getDirections');
  String get viewDetails  => _t('viewDetails');
  String get startLabel   => _t('startLabel');
  String get endLabel     => _t('endLabel');
  String get stopLabel    => _t('stopLabel');

  // ── String tables ────────────────────────────────────────────────────────────

  static const _strings = <String, Map<String, String>>{
    // ── English ────────────────────────────────────────────────────────────────
    'en': {
      'appName': 'TravelLanka',
      'retry': 'Retry',
      'cancel': 'Cancel',
      'save': 'Save',
      'loading': 'Loading…',
      'error': 'Error',
      'signOut': 'Sign Out',
      'close': 'Close',
      'search': 'Search',
      'update': 'Update',
      'delete': 'Delete',
      'notSet': 'Not set',
      // Home
      'welcomeBack': 'Welcome back,',
      'homeSubtitle': 'Ready to explore Sri Lanka? Plan your perfect trip.',
      'yourLocation': 'You are here',
      'locationUnknown': 'Location unknown',
      'detect': 'Detect',
      'detecting': 'Detecting…',
      'nearby': 'Nearby',
      'planADayOut': 'Plan a Day Out',
      'planDayOutDesc': 'Perfect for a quick spontaneous local adventure',
      'smartDayPlanner': 'Smart Day Planner',
      'smartPlannerDesc': 'Weather-aware plan with real-time places & food',
      'quickActions': 'Quick Actions',
      'planTrip': 'Plan Trip',
      'aiChat': 'AI Chat',
      'savedLabel': 'Saved',
      'explore': 'Explore',
      'weatherLabel': 'Weather',
      'routeCalc': 'Route Calc',
      // Auth
      'signIn': 'Sign In',
      'signUp': 'Sign Up',
      'emailHint': 'Email',
      'passwordHint': 'Password',
      'fullName': 'Full Name',
      'continueWithGoogle': 'Sign In with Google',
      'alreadyHaveAccount': 'Already have an account?',
      'dontHaveAccount': "Don't have an account: ",
      'register': 'Register',
      'tagline': 'Travel Like Never Before',
      'back': 'Back',
      // Profile
      'profile': 'Profile',
      'account': 'Account',
      'appearance': 'Appearance',
      'stats': 'Stats',
      'dangerZone': 'Danger Zone',
      'displayName': 'Display Name',
      'emailLabel': 'Email',
      'passwordLabel': 'Password',
      'signInMethod': 'Sign-in method',
      'theme': 'Theme',
      'darkMode': 'Dark mode',
      'lightMode': 'Light mode',
      'savedTripsLabel': 'Saved trips',
      'deleteAccount': 'Delete Account',
      'deleteAccountTitle': 'Delete account?',
      'deleteAccountConfirm': 'This will permanently delete your account and all saved trips. This cannot be undone.',
      'language': 'Language',
      'appLanguage': 'App Language',
      'langEn': 'English',
      'langSi': 'සිංහල',
      'langTa': 'தமிழ்',
      // Plan Trip
      'planTripTitle': 'Plan Your Trip',
      'destination': 'Destination',
      'startLocation': 'Start Location',
      'travelers': 'Travelers',
      'travelDays': 'Days',
      'generateItinerary': 'Generate Itinerary',
      // Chat
      'aiChatTitle': 'AI Travel Assistant',
      'chatHint': 'Ask about Sri Lanka…',
      // Weather
      'getWeather': 'Get Weather',
      'feelsLike': 'Feels like',
      'humidity': 'Humidity',
      'windSpeed': 'Wind Speed',
      'outdoorFriendly': 'Outdoor Friendly',
      'indoorRecommended': 'Indoor Recommended',
      // Nearby
      'nearbyTitle': 'Nearby Places',
      'attractions': 'Attractions',
      'restaurants': 'Restaurants',
      'hotels': 'Hotels',
      // Smart Planner
      'buildMyPlan': 'Build My Day Plan',
      'placesToVisit': 'Places to Visit',
      'whereToEat': 'Where to Eat',
      'calculateRoute': 'Calculate Full Route',
      // Distance Calc
      'routeCalcTitle': 'Route Calculator',
      'stops': 'Stops',
      'addStop': 'Add Another Stop',
      'transportMode': 'Transport Mode',
      'driving': 'Driving',
      'walking': 'Walking',
      'cycling': 'Cycling',
      'transit': 'Transit',
      'calculateRouteBtn': 'Calculate Route',
      'routeSummary': 'Route Summary',
      'totalDistance': 'Total Distance',
      'totalDuration': 'Total Duration',
      'legBreakdown': 'Leg Breakdown',
      // Travel Preferences
      'travelPreferences': 'Travel Preferences',
      'defaults_': 'Defaults',
      'travelStyle': 'Travel Style',
      'tripDuration': 'Trip Duration',
      'budgetLkr': 'Budget (LKR)',
      'groupSize': 'Group Size',
      'travelPace': 'Travel Pace',
      'accommodation': 'Accommodation',
      'returnToStart': 'Return to Start',
      'interests': 'Interests',
      'foodPreferences': 'Food Preferences',
      'transportPreferences': 'Transport Preferences',
      // Explore / Saved
      'exploreTitle': 'Explore Sri Lanka',
      'savedTripsTitle': 'Saved Trips',
      'noSavedTrips': 'No saved trips yet.',
      // General
      'day': 'Day',
      'hotel': 'Hotel',
      'morning': 'Morning',
      'afternoon': 'Afternoon',
      'evening': 'Evening',
      'getDirections': 'Get Directions',
      'viewDetails': 'View Details',
      'startLabel': 'Start',
      'endLabel': 'End',
      'stopLabel': 'Stop',
    },

    // ── Sinhala ────────────────────────────────────────────────────────────────
    'si': {
      'appName': 'ට්‍රැවල් ලංකා',
      'retry': 'නැවත උත්සාහ කරන්න',
      'cancel': 'අවලංගු',
      'save': 'සුරකින්න',
      'loading': 'පූරණය වෙමින්…',
      'error': 'දෝෂය',
      'signOut': 'ඉවත් වන්න',
      'close': 'වසන්න',
      'search': 'සොයන්න',
      'update': 'යාවත්කාලීන',
      'delete': 'මකන්න',
      'notSet': 'සකසා නැත',
      // Home
      'welcomeBack': 'නැවත සාදරයෙන් පිළිගනිමු,',
      'homeSubtitle': 'ශ්‍රී ලංකාව ගවේෂණය කිරීමට සූදානම්ද? ඔබේ ගමන සැලසුම් කරන්න.',
      'yourLocation': 'ඔබ මෙහි සිටී',
      'locationUnknown': 'ස්ථානය නොදනී',
      'detect': 'හඳුනා ගන්න',
      'detecting': 'හඳුනා ගැනීම…',
      'nearby': 'ආසන්නයේ',
      'planADayOut': 'දවස සැලසුම් කරන්න',
      'planDayOutDesc': 'ක්ෂණික ගමනක් සඳහා වඩාත් සුදුසුය',
      'smartDayPlanner': 'ස්මාට් දවස් සැලසුම',
      'smartPlannerDesc': 'කාලගුණ ඇසුරු කළ ස්ථාන හා ආහාර සැලැස්ම',
      'quickActions': 'ඉක්මන් ක්‍රියා',
      'planTrip': 'ගමන සැලසුම',
      'aiChat': 'AI කතාබහ',
      'savedLabel': 'සුරකින ලද',
      'explore': 'ගවේෂණය',
      'weatherLabel': 'කාලගුණය',
      'routeCalc': 'මාර්ග ගණනය',
      // Auth
      'signIn': 'පිවිසෙන්න',
      'signUp': 'ලියාපදිංචි වන්න',
      'emailHint': 'විද්‍යුත් තැපෑල',
      'passwordHint': 'මුරපදය',
      'fullName': 'සම්පූර්ණ නම',
      'continueWithGoogle': 'Google සමඟ පිවිසෙන්න',
      'alreadyHaveAccount': 'දැනටමත් ගිණුමක් තිබේද?',
      'dontHaveAccount': 'ගිණුමක් නොමැතිද: ',
      'register': 'ලියාපදිංචිය',
      'tagline': 'කිසිදා නොසිදු ලෙස ගමන් කරන්න',
      'back': 'ආපසු',
      // Profile
      'profile': 'පැතිකඩ',
      'account': 'ගිණුම',
      'appearance': 'දෘශ්‍යය',
      'stats': 'සංඛ්‍යාලේඛන',
      'dangerZone': 'භයානක කලාපය',
      'displayName': 'පෙන්නුම් නම',
      'emailLabel': 'විද්‍යුත් තැපෑල',
      'passwordLabel': 'මුරපදය',
      'signInMethod': 'පිවිසීමේ ක්‍රමය',
      'theme': 'තේමාව',
      'darkMode': 'අඳුරු ප්‍රකාරය',
      'lightMode': 'ආලෝකිත ප්‍රකාරය',
      'savedTripsLabel': 'සුරකින ලද ගමන්',
      'deleteAccount': 'ගිණුම මකන්න',
      'deleteAccountTitle': 'ගිණුම මකන්නද?',
      'deleteAccountConfirm': 'ඔබේ ගිණුම සහ සියලු ගමන් ස්ථිරවම මකා දැමේ. මෙය ආපසු හැරවිය නොහැක.',
      'language': 'භාෂාව',
      'appLanguage': 'යෙදුම් භාෂාව',
      'langEn': 'English',
      'langSi': 'සිංහල',
      'langTa': 'தமிழ்',
      // Plan Trip
      'planTripTitle': 'ගමන සැලසුම් කරන්න',
      'destination': 'ගමනාන්තය',
      'startLocation': 'ආරම්භක ස්ථානය',
      'travelers': 'සංචාරකයන්',
      'travelDays': 'දින',
      'generateItinerary': 'ගමන් කාලසටහන සාදන්න',
      // Chat
      'aiChatTitle': 'AI සංචාර සහායක',
      'chatHint': 'ශ්‍රී ලංකාව ගැන අසන්න…',
      // Weather
      'getWeather': 'කාලගුණය ලබා ගන්න',
      'feelsLike': 'දැනෙන ආකාරය',
      'humidity': 'ආර්ද්‍රතාවය',
      'windSpeed': 'සුළං වේගය',
      'outdoorFriendly': 'එළිමහන් ක්‍රියා සඳහා සුදුසු',
      'indoorRecommended': 'ගෙදර රැඳීම නිර්දේශිතය',
      // Nearby
      'nearbyTitle': 'ආසන්නතම ස්ථාන',
      'attractions': 'ආකර්ෂණ',
      'restaurants': 'ආපනශාලා',
      'hotels': 'හෝටල්',
      // Smart Planner
      'buildMyPlan': 'දවස් සැලැස්ම සාදන්න',
      'placesToVisit': 'නැරඹිය යුතු ස්ථාන',
      'whereToEat': 'ආහාර ගැනීමට',
      'calculateRoute': 'සම්පූර්ණ මාර්ගය ගණනය',
      // Distance Calc
      'routeCalcTitle': 'මාර්ග ගණකය',
      'stops': 'නවත්වන ස්ථාන',
      'addStop': 'තවත් නවතුමක් එකතු කරන්න',
      'transportMode': 'ප්‍රවාහන ආකාරය',
      'driving': 'රිය පැදවීම',
      'walking': 'ඇවිදීම',
      'cycling': 'බයිසිකල් පැදීම',
      'transit': 'රථ වාහන',
      'calculateRouteBtn': 'මාර්ගය ගණනය කරන්න',
      'routeSummary': 'මාර්ග සාරාංශය',
      'totalDistance': 'සම්පූර්ණ දුර',
      'totalDuration': 'සම්පූර්ණ කාලය',
      'legBreakdown': 'කොටස් විස්තරය',
      // Travel Preferences
      'travelPreferences': 'සංචාර මනාපයන්',
      'defaults_': 'පෙරනිමිය',
      'travelStyle': 'සංචාර ශෛලය',
      'tripDuration': 'ගමන් කාලය',
      'budgetLkr': 'අයවැය (LKR)',
      'groupSize': 'කණ්ඩායම් ප්‍රමාණය',
      'travelPace': 'සංචාර වේගය',
      'accommodation': 'නවාතැන',
      'returnToStart': 'ආරම්භයට ආපසු',
      'interests': 'කැමැත්ත',
      'foodPreferences': 'ආහාර මනාපයන්',
      'transportPreferences': 'ප්‍රවාහන මනාපයන්',
      // Explore / Saved
      'exploreTitle': 'ශ්‍රී ලංකාව ගවේෂණය',
      'savedTripsTitle': 'සුරකින ලද ගමන්',
      'noSavedTrips': 'සුරකින ලද ගමන් නොමැත.',
      // General
      'day': 'දිනය',
      'hotel': 'හෝටලය',
      'morning': 'උදෑසන',
      'afternoon': 'දහවල්',
      'evening': 'සවස',
      'getDirections': 'දිශාව ලබා ගන්න',
      'viewDetails': 'විස්තර බලන්න',
      'startLabel': 'ආරම්භය',
      'endLabel': 'අවසානය',
      'stopLabel': 'නවතුම',
    },

    // ── Tamil ──────────────────────────────────────────────────────────────────
    'ta': {
      'appName': 'டிராவல் இலங்கை',
      'retry': 'மீண்டும் முயற்சி',
      'cancel': 'ரத்து செய்',
      'save': 'சேமி',
      'loading': 'ஏற்றுகிறது…',
      'error': 'பிழை',
      'signOut': 'வெளியேறு',
      'close': 'மூடு',
      'search': 'தேடு',
      'update': 'புதுப்பி',
      'delete': 'நீக்கு',
      'notSet': 'அமைக்கப்படவில்லை',
      // Home
      'welcomeBack': 'மீண்டும் வரவேற்கிறோம்,',
      'homeSubtitle': 'இலங்கையை ஆராய தயாரா? உங்கள் பயணத்தை திட்டமிடுங்கள்.',
      'yourLocation': 'நீங்கள் இங்கே இருக்கிறீர்கள்',
      'locationUnknown': 'இடம் தெரியவில்லை',
      'detect': 'கண்டறி',
      'detecting': 'கண்டறிகிறது…',
      'nearby': 'அருகில்',
      'planADayOut': 'ஒரு நாள் திட்டம்',
      'planDayOutDesc': 'திடீர் உல்லாசப் பயணத்திற்கு ஏற்றது',
      'smartDayPlanner': 'ஸ்மார்ட் நாள் திட்டமிடி',
      'smartPlannerDesc': 'வானிலை கணிப்பு மற்றும் நேரடி இடங்களுடன் திட்டம்',
      'quickActions': 'விரைவு செயல்கள்',
      'planTrip': 'பயணம் திட்டமிடு',
      'aiChat': 'AI அரட்டை',
      'savedLabel': 'சேமிக்கப்பட்டவை',
      'explore': 'ஆராய்',
      'weatherLabel': 'வானிலை',
      'routeCalc': 'வழி கணக்கிடு',
      // Auth
      'signIn': 'உள்நுழை',
      'signUp': 'பதிவு செய்',
      'emailHint': 'மின்னஞ்சல்',
      'passwordHint': 'கடவுச்சொல்',
      'fullName': 'முழு பெயர்',
      'continueWithGoogle': 'Google மூலம் உள்நுழை',
      'alreadyHaveAccount': 'ஏற்கனவே கணக்கு உள்ளதா?',
      'dontHaveAccount': 'கணக்கு இல்லையா: ',
      'register': 'பதிவு',
      'tagline': 'எப்போதும் இல்லாத அனுபவத்தில் பயணியுங்கள்',
      'back': 'பின்',
      // Profile
      'profile': 'சுயவிவரம்',
      'account': 'கணக்கு',
      'appearance': 'தோற்றம்',
      'stats': 'புள்ளிவிவரங்கள்',
      'dangerZone': 'ஆபத்தான பகுதி',
      'displayName': 'காட்சிப் பெயர்',
      'emailLabel': 'மின்னஞ்சல்',
      'passwordLabel': 'கடவுச்சொல்',
      'signInMethod': 'உள்நுழைவு முறை',
      'theme': 'தீம்',
      'darkMode': 'இருண்ட பயன்முறை',
      'lightMode': 'ஒளி பயன்முறை',
      'savedTripsLabel': 'சேமிக்கப்பட்ட பயணங்கள்',
      'deleteAccount': 'கணக்கை நீக்கு',
      'deleteAccountTitle': 'கணக்கை நீக்கவா?',
      'deleteAccountConfirm': 'உங்கள் கணக்கும் அனைத்து சேமிக்கப்பட்ட பயணங்களும் நிரந்தரமாக நீக்கப்படும். இதை மீண்டும் செய்ய முடியாது.',
      'language': 'மொழி',
      'appLanguage': 'பயன்பாட்டு மொழி',
      'langEn': 'English',
      'langSi': 'සිංහල',
      'langTa': 'தமிழ்',
      // Plan Trip
      'planTripTitle': 'பயணம் திட்டமிடு',
      'destination': 'இலக்கு',
      'startLocation': 'தொடக்க இடம்',
      'travelers': 'பயணிகள்',
      'travelDays': 'நாட்கள்',
      'generateItinerary': 'பயண அட்டவணை உருவாக்கு',
      // Chat
      'aiChatTitle': 'AI பயண உதவியாளர்',
      'chatHint': 'இலங்கையைப் பற்றி கேளுங்கள்…',
      // Weather
      'getWeather': 'வானிலை பெறு',
      'feelsLike': 'உணர்வு',
      'humidity': 'ஈரப்பதம்',
      'windSpeed': 'காற்று வேகம்',
      'outdoorFriendly': 'வெளிப்புற செயல்களுக்கு ஏற்றது',
      'indoorRecommended': 'உள்ளே இருப்பது நல்லது',
      // Nearby
      'nearbyTitle': 'அருகிலுள்ள இடங்கள்',
      'attractions': 'சுற்றுலா தலங்கள்',
      'restaurants': 'உணவகங்கள்',
      'hotels': 'ஹோட்டல்கள்',
      // Smart Planner
      'buildMyPlan': 'என் நாள் திட்டம் உருவாக்கு',
      'placesToVisit': 'பார்க்க வேண்டிய இடங்கள்',
      'whereToEat': 'எங்கே சாப்பிட வேண்டும்',
      'calculateRoute': 'முழு வழியை கணக்கிடு',
      // Distance Calc
      'routeCalcTitle': 'வழி கணக்கிடி',
      'stops': 'நிறுத்தங்கள்',
      'addStop': 'மேலும் ஒரு நிறுத்தம் சேர்',
      'transportMode': 'போக்குவரத்து முறை',
      'driving': 'வாகனம்',
      'walking': 'நடை',
      'cycling': 'சைக்கிள்',
      'transit': 'பொது போக்குவரத்து',
      'calculateRouteBtn': 'வழி கணக்கிடு',
      'routeSummary': 'வழி சுருக்கம்',
      'totalDistance': 'மொத்த தூரம்',
      'totalDuration': 'மொத்த நேரம்',
      'legBreakdown': 'கட்ட விவரம்',
      // Travel Preferences
      'travelPreferences': 'பயண விருப்பங்கள்',
      'defaults_': 'இயல்புநிலை',
      'travelStyle': 'பயண பாணி',
      'tripDuration': 'பயண காலம்',
      'budgetLkr': 'பட்ஜெட் (LKR)',
      'groupSize': 'குழு அளவு',
      'travelPace': 'பயண வேகம்',
      'accommodation': 'தங்குமிடம்',
      'returnToStart': 'தொடக்கத்திற்கு திரும்பு',
      'interests': 'ஆர்வங்கள்',
      'foodPreferences': 'உணவு விருப்பங்கள்',
      'transportPreferences': 'போக்குவரத்து விருப்பங்கள்',
      // Explore / Saved
      'exploreTitle': 'இலங்கையை ஆராயுங்கள்',
      'savedTripsTitle': 'சேமிக்கப்பட்ட பயணங்கள்',
      'noSavedTrips': 'இன்னும் பயணங்கள் சேமிக்கப்படவில்லை.',
      // General
      'day': 'நாள்',
      'hotel': 'ஹோட்டல்',
      'morning': 'காலை',
      'afternoon': 'மதியம்',
      'evening': 'மாலை',
      'getDirections': 'திசைகள் பெறு',
      'viewDetails': 'விவரங்கள் பார்',
      'startLabel': 'தொடக்கம்',
      'endLabel': 'முடிவு',
      'stopLabel': 'நிறுத்தம்',
    },
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      ['en', 'si', 'ta'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
