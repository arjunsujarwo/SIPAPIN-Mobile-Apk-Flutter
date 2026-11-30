class SupabaseConfig {
  // Mencegah class konfigurasi dibuat sebagai objek.
  SupabaseConfig._();

  // Nilai diambil dari --dart-define saat aplikasi dijalankan.
  static const String projectUrl = String.fromEnvironment('SUPABASE_URL');

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  // Memastikan konfigurasi tersedia sebelum inisialisasi.
  static bool get isConfigured =>
      projectUrl.isNotEmpty && publishableKey.isNotEmpty;
}
