String? validateContentTitle(String? value) {
  final text = value?.trim() ?? '';
  return text.length < 2 || text.length > 160
      ? 'Judul harus berisi 2–160 karakter.'
      : null;
}

String? validateContentOrder(String? value) {
  final order = int.tryParse(value?.trim() ?? '');
  return order == null || order < 0 || order > 9999
      ? 'Urutan harus berupa bilangan bulat 0–9999.'
      : null;
}

String? validateContentUrl(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;
  final uri = Uri.tryParse(text);
  return text.length > 2048 ||
          RegExp(r'\s').hasMatch(text) ||
          uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty
      ? 'Gunakan URL HTTPS yang valid, misalnya https://contoh.com/materi.'
      : null;
}

String? validateFocusDuration(String? value) {
  final minutes = int.tryParse(value?.trim() ?? '');
  return minutes == null || minutes < 5 || minutes > 60
      ? 'Durasi fokus harus berupa bilangan bulat 5–60 menit.'
      : null;
}
