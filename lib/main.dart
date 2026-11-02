import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:store_management/provider/theme_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/splash_screen.dart';

/// =======================================================
/// MAIN SUPABASE
/// =======================================================
///
/// আপনার বর্তমান Store Management-এর জন্য ব্যবহার হবে।
late final SupabaseClient supabase;

/// =======================================================
/// WORKER SUPABASE
/// =======================================================
///
/// শুধুমাত্র Worker List আনার জন্য ব্যবহার হবে।
late final SupabaseClient workerSupabase;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // =====================================================
  // LOAD .ENV
  // =====================================================
  await dotenv.load(fileName: ".env");

  // =====================================================
  // MAIN SUPABASE CONFIG
  // =====================================================
  final supabaseUrl = dotenv.env['SUPABASE_URL'];
  final supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'];

  if (supabaseUrl == null || supabaseUrl.isEmpty) {
    throw Exception('SUPABASE_URL is missing in .env');
  }

  if (supabaseAnonKey == null || supabaseAnonKey.isEmpty) {
    throw Exception('SUPABASE_ANON_KEY is missing in .env');
  }

  // =====================================================
  // WORKER SUPABASE CONFIG
  // =====================================================
  final workerSupabaseUrl = dotenv.env['WORKER_SUPABASE_URL'];

  final workerSupabaseAnonKey = dotenv.env['WORKER_SUPABASE_ANON_KEY'];

  if (workerSupabaseUrl == null || workerSupabaseUrl.isEmpty) {
    throw Exception('WORKER_SUPABASE_URL is missing in .env');
  }

  if (workerSupabaseAnonKey == null || workerSupabaseAnonKey.isEmpty) {
    throw Exception('WORKER_SUPABASE_ANON_KEY is missing in .env');
  }

  // =====================================================
  // INITIALIZE MAIN SUPABASE
  // =====================================================
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);

  supabase = Supabase.instance.client;

  // =====================================================
  // INITIALIZE WORKER SUPABASE
  // =====================================================
  //
  // এখানে আলাদা authentication/user তৈরি হচ্ছে না।
  // শুধু দ্বিতীয় Supabase project-এর database client তৈরি হচ্ছে।
  workerSupabase = SupabaseClient(workerSupabaseUrl, workerSupabaseAnonKey);

  // =====================================================
  // RUN APP
  // =====================================================
  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Workshop IMS',
      debugShowCheckedModeBanner: false,

      theme: Provider.of<ThemeProvider>(context).themeData,

      home: SplashScreen(),

    );
  }
}
