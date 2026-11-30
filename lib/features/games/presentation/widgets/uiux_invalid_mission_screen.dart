import 'package:flutter/material.dart';

/// Allows learners to leave an unavailable mission without losing the app.
class UiUxInvalidMissionScreen extends StatelessWidget {
  const UiUxInvalidMissionScreen({super.key, required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40),
            const SizedBox(height: 12),
            const Text(
              'Konfigurasi mission tidak valid. Misi belum dapat dimainkan. Kembali dan hubungi admin agar misi diperbaiki.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Kembali'),
            ),
          ],
        ),
      ),
    ),
  );
}
