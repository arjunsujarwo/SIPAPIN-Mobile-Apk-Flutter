
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/supabase_config.dart';

Future<void> main() async {
  // Menyiapkan Flutter sebelum plugin diinisialisasi.
  WidgetsFlutterBinding.ensureInitialized();

  // Jangan menjalankan aplikasi dengan konfigurasi palsu.
  if (!SupabaseConfig.isConfigured) {
    runApp(const ConfigurationErrorApp());
    return;
  }

  // Menginisialisasi client Supabase satu kali.
  await Supabase.initialize(
    url: SupabaseConfig.projectUrl,
    publishableKey: SupabaseConfig.publishableKey,
  );

  runApp(const SiLearningApp());
}

class ConfigurationErrorApp extends StatelessWidget {
  const ConfigurationErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Konfigurasi Supabase belum tersedia.\n'
              'Jalankan aplikasi dengan SUPABASE_URL '
              'dan SUPABASE_PUBLISHABLE_KEY.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
