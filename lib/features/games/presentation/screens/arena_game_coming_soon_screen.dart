import 'package:flutter/material.dart';

import '../../../../core/branding/app_brand.dart';

class ArenaGameComingSoonScreen extends StatelessWidget {
  const ArenaGameComingSoonScreen({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.features,
    super.key,
  });

  final String title;
  final String subtitle;
  final String description;

  final IconData icon;

  final List<ComingSoonFeature> features;

  static const _navy = Color(0xFF152C62);
  static const _blue = Color(0xFF315BB9);
  static const _gold = Color(0xFFFFD66D);
  static const _background = Color(0xFFF5F7FC);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(
          title,
          style: const TextStyle(color: _navy, fontWeight: FontWeight.w900),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              children: [
                _buildHero(),

                const SizedBox(height: 20),

                _buildGamePreview(),

                const SizedBox(height: 20),

                _buildFooter(context),

                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 24, 18, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_navy, _blue]),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _gold,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'COMING SOON',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 9,
                      letterSpacing: 1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                Row(
                  children: [
                    Icon(icon, color: _gold, size: 30),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 7),

                Text(
                  subtitle,
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  description,
                  style: const TextStyle(
                    color: Color(0xFFDCE6FF),
                    height: 1.5,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 15),

          SizedBox(
            width: 135,
            child: Stack(
              children: [
                Image.asset(AppBrand.mascotAsset, fit: BoxFit.contain),

                Positioned(
                  right: 0,
                  top: 5,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: _gold,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: _navy, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGamePreview() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'GAMEPLAY YANG AKAN HADIR',
            style: TextStyle(
              color: _blue,
              fontSize: 9,
              letterSpacing: 1,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Apa yang akan kamu mainkan?',
            style: TextStyle(
              color: _navy,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Setiap mission dirancang sebagai simulasi praktik, bukan sekadar soal pilihan ganda.',
            style: TextStyle(
              color: Color(0xFF707B8E),
              fontSize: 11,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 18),

          for (var index = 0; index < features.length; index++) ...[
            _FeatureCard(number: index + 1, feature: features[index]),

            if (index != features.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D2),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.construction_rounded, color: Color(0xFFB67A00)),

          const SizedBox(width: 10),

          const Expanded(
            child: Text(
              'Game ini sedang dikembangkan. '
              'Kategori tetap ditampilkan agar kamu dapat melihat roadmap Arena Game SIPAPIN.',
              style: TextStyle(color: _navy, fontSize: 10, height: 1.5),
            ),
          ),

          const SizedBox(width: 10),

          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Kembali'),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.number, required this.feature});

  final int number;
  final ComingSoonFeature feature;

  static const _navy = Color(0xFF152C62);
  static const _gold = Color(0xFFFFD66D);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE1E7F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _navy,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(feature.icon, color: _gold, size: 22),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${number.toString().padLeft(2, '0')} • ${feature.title}',
                  style: const TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  feature.description,
                  style: const TextStyle(
                    color: Color(0xFF6F798B),
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ComingSoonFeature {
  const ComingSoonFeature({
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final IconData icon;
}
