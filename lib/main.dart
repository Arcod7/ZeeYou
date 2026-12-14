import 'package:package_info_plus/package_info_plus.dart';
import 'package:zeeyou/tools/app_info.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:motion/motion.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zeeyou/firebase_options.dart';
import 'package:zeeyou/screens/auth.dart';
import 'package:zeeyou/screens/home.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zeeyou/tools/theme.dart';

import 'package:zeeyou/l10n/app_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

void main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  await Motion.instance.initialize();
  Motion.instance.setUpdateInterval(60.fps);
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // Web OAuth client from google-services.json (public); Android needs it to get an ID token for Firebase.
  await GoogleSignIn.instance.initialize(
      serverClientId:
          '427624094170-t33tnre7f38vq4o6eq3bp35pnlmkc3ok.apps.googleusercontent.com');
  appVersion = (await PackageInfo.fromPlatform()).version;
  runApp(const ProviderScope(child: App()));
}

class App extends StatefulWidget {
  const App({super.key});

  static void setLocale(BuildContext context, Locale newLocale) async {
    _AppState? state = context.findAncestorStateOfType<_AppState>();

    var prefs = await SharedPreferences.getInstance();
    prefs.setString('languageCode', newLocale.languageCode);
    prefs.setString('countryCode', newLocale.countryCode ?? '');

    state?.setLocale(newLocale);
  }

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  final _authState = FirebaseAuth.instance.authStateChanges(); // subscribe once
  bool creatingAccount = false;
  Locale _locale = const Locale('en');

  void setLocale(Locale value) {
    setState(() {
      _locale = value;
    });
  }

  @override
  void initState() {
    super.initState();
    //TODO: get user locale if o
    // Localizations.localeOf(context);
    _fetchLocale(const Locale('en', 'US')).then((locale) {
      setLocale(locale);
    });
    FlutterNativeSplash.remove();
  }

  Future<Locale> _fetchLocale(Locale defaultLocale) async {
    var prefs = await SharedPreferences.getInstance();

    String languageCode =
        prefs.getString('languageCode') ?? defaultLocale.languageCode;
    String? countryCode =
        prefs.getString('countryCode') ?? defaultLocale.countryCode;

    return Locale(languageCode, countryCode);
  }

  @override
  Widget build(BuildContext context) {
    bool creatingAccount = false;
    return MaterialApp(
      title: 'ZeeYou',
      theme: theme,
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      debugShowCheckedModeBanner: false,
      home: StreamBuilder(
        stream: _authState,
        builder: (ctx, snapshot) {
          // if (snapshot.connectionState == ConnectionState.waiting) {
          //   return const SplashScreen();
          // }
          if (snapshot.hasData) {
            if (creatingAccount) {
              return Scaffold(
                appBar: AppBar(title: const Text('Creating account')),
                body: const Center(child: CircularProgressIndicator.adaptive()),
              );
            }
            // return const ThemeTestScreen();
            return const HomeScreen();
          }
          return AuthScreen(
              setCreatingAccount: (value) =>
                  setState(() => creatingAccount = value));
        },
      ),
    );
  }
}
