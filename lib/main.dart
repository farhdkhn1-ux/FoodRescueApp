import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/home_shell.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String supabaseUrl = const String.fromEnvironment('SUPABASE_URL');
  String supabaseAnonKey = const String.fromEnvironment('SUPABASE_ANON_KEY');

  try {
    await dotenv.load(fileName: '.env');
    if (supabaseUrl.isEmpty) {
      supabaseUrl = (dotenv.env['SUPABASE_URL'] ?? '').trim();
    }
    if (supabaseAnonKey.isEmpty) {
      supabaseAnonKey = (dotenv.env['SUPABASE_ANON_KEY'] ?? '').trim();
    }
  } catch (_) {
    // Jika dijalankan dengan --dart-define tanpa file .env lokal
  }

  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
    );
  }

  runApp(FoodRescueApp(isConfigured: supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty));
}

class FoodRescueApp extends StatelessWidget {
  final bool isConfigured;

  const FoodRescueApp({super.key, this.isConfigured = true});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Food Rescue',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: isConfigured
          ? const HomeShell()
          : const _EnvMissingScreen(),
    );
  }
}

class _EnvMissingScreen extends StatelessWidget {
  const _EnvMissingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Konfigurasi Supabase belum ditemukan.\nSalin .env.example menjadi .env lalu isi SUPABASE_URL dan SUPABASE_ANON_KEY.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
