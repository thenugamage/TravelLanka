import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n/app_localizations.dart';
import 'screens/landing_page.dart';
import 'screens/home_screen.dart';
import 'services/auth_service.dart';
import 'services/locale_service.dart';
import 'services/location_service.dart';
import 'services/preferences_service.dart';

// Global theme notifier — update this to switch theme app-wide.
final themeNotifier = ValueNotifier<ThemeMode>(ThemeMode.dark);

Future<void> _loadThemePref() async {
  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('dark_mode') ?? true;
  themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
}

Future<void> saveThemePref(bool isDark) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('dark_mode', isDark);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _loadThemePref();
  await LocationService.instance.init();
  await LocaleService.instance.init();
  await PreferencesService.instance.init();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const TravelLankaApp());
}

// ── Theme definitions ──────────────────────────────────────────────────────────

final _darkTheme = ThemeData(
  brightness: Brightness.dark,
  useMaterial3: true,
  colorScheme: const ColorScheme.dark(
    primary: Color(0xFF2176FF),
    secondary: Color(0xFF40C9A2),
    surface: Color(0xFF1A2035),
    onPrimary: Colors.white,
    onSurface: Color(0xFFFDFFFC),
    outline: Color(0xFF2176FF),
  ),
  scaffoldBackgroundColor: const Color(0xFF0E1320),
  appBarTheme: const AppBarTheme(
    backgroundColor: Color(0xFF141115),
    foregroundColor: Color(0xFFFDFFFC),
    elevation: 0,
    surfaceTintColor: Colors.transparent,
  ),
  cardColor: const Color(0xFF1A2035),
  dividerColor: Colors.white12,
);

final _lightTheme = ThemeData(
  brightness: Brightness.light,
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF2176FF),
    brightness: Brightness.light,
  ),
  scaffoldBackgroundColor: const Color(0xFFF5F7FA),
  appBarTheme: const AppBarTheme(
    elevation: 0,
    surfaceTintColor: Colors.transparent,
  ),
);

// ── App root ──────────────────────────────────────────────────────────────────

class TravelLankaApp extends StatelessWidget {
  const TravelLankaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, mode, _) => ListenableBuilder(
        listenable: LocaleService.instance,
        builder: (_, _) => MaterialApp(
          title: 'TravelLanka',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: _lightTheme,
          darkTheme: _darkTheme,
          locale: LocaleService.instance.locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const _AuthGate(),
        ),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: AuthService.isLoggedIn(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Color(0xFF2AABEE),
            body: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          );
        }
        return snapshot.data == true ? const HomeScreen() : const LandingPage();
      },
    );
  }
}
