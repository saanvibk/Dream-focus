import 'package:flutter/material.dart';
import 'dart:async';
import 'farm/farm_page.dart';
export 'farm/farm_store.dart' show coinsFor;
import 'services/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const ink = Color(0xFF18352A);
const muted = Color(0xFF5F7164);
const surface = Color(0xFFF5F0E6);
const lavender = Color(0xFFD9E7C5);
const violet = Color(0xFF2D6648);
const mint = Color(0xFFDDE9C8);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('[AUTH_DEBUG] Supabase initialization started');
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  debugPrint('[AUTH_DEBUG] Supabase initialization completed');
  runApp(const DreamFocusApp());
}

class DreamFocusApp extends StatefulWidget {
  const DreamFocusApp({super.key});

  @override
  State<DreamFocusApp> createState() => _DreamFocusAppState();
}

class _DreamFocusAppState extends State<DreamFocusApp> {
  ThemeMode _themeMode = ThemeMode.light;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    try {
      _authSubscription = supabase.auth.onAuthStateChange.listen((state) {
        debugPrint(
          '[AUTH_DEBUG] onAuthStateChange: event=${state.event}, userExists=${state.session?.user != null}, sessionExists=${state.session != null}',
        );
        setState(() {});
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DreamFocus',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: surface,
        colorScheme: ColorScheme.fromSeed(seedColor: violet),
        fontFamily: 'Arial',
        cardTheme: CardThemeData(
          color: const Color(0xFFFFFCF4),
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: const RoundedRectangleBorder(
            side: BorderSide(color: ink, width: 2),
            borderRadius: BorderRadius.all(Radius.circular(6)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: violet,
            foregroundColor: Colors.white,
            shape: const RoundedRectangleBorder(
              side: BorderSide(color: ink, width: 2),
              borderRadius: BorderRadius.all(Radius.circular(5)),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: ink,
            side: const BorderSide(color: ink, width: 2),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(5)),
            ),
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: violet,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF11131A),
        cardColor: const Color(0xFF1B1E28),
        fontFamily: 'Arial',
      ),
      themeMode: _themeMode,
      home: FarmPage(
        key: ValueKey(currentSupabaseUser?.id),
        userId: currentSupabaseUser?.id,
        onLogout: () => supabase.auth.signOut(),
        isDark: _themeMode == ThemeMode.dark,
        onThemeChanged: (value) => setState(() {
          _themeMode = value ? ThemeMode.dark : ThemeMode.light;
        }),
      ),
    );
  }
}

String formatDuration(Duration duration) {
  final hours = duration.inHours.toString().padLeft(2, '0');
  final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
  final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
  return '$hours:$minutes:$seconds';
}
