part of 'admin_dashboard_screen.dart';

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.name, required this.onCourses});
  final String name;
  final VoidCallback onCourses;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 600;
      final stackedHeading =
          constraints.maxWidth < 340 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.3;
      final firstName = name.trim().isEmpty
          ? 'Admin'
          : name.trim().split(RegExp(r'\s+')).first;
      final heading = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RUANG KELOLA SIPAPIN',
            style: TextStyle(
              color: AdminPalette.gold,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Halo, $firstName!\nMari tumbuhkan ilmu.',
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 24 : 31,
              height: 1.25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
            ),
          ),
        ],
      );
      final description = const Text(
        'Pantau pengguna, rapikan kursus, dan siapkan pengalaman belajar terbaik hari ini.',
        style: TextStyle(color: Color(0xFFD8E3F8), fontSize: 13, height: 1.7),
      );
      final mascot = Image.asset(
        AppBrand.analyticsMascotAsset,
        width: compact ? 105 : 200,
        height: compact ? 132 : 215,
        fit: BoxFit.contain,
        semanticLabel: 'Maskot SIPAPIN membantu admin memantau pembelajaran',
        filterQuality: FilterQuality.medium,
      );
      final button = FilledButton.icon(
        key: const ValueKey('admin-hero-courses'),
        onPressed: onCourses,
        style: FilledButton.styleFrom(
          backgroundColor: AdminPalette.gold,
          foregroundColor: AdminPalette.navy,
        ),
        icon: const Icon(Icons.menu_book_outlined, size: 18),
        label: const Text('Kelola kursus'),
      );
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AdminPalette.navy, Color(0xFF2954A5)],
            begin: Alignment.centerLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 20 : 30,
            vertical: compact ? 22 : 18,
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (stackedHeading) ...[
                      heading,
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: description),
                          const SizedBox(width: 8),
                          SizedBox(width: 78, height: 100, child: mascot),
                        ],
                      ),
                    ] else ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: heading),
                          const SizedBox(width: 6),
                          mascot,
                        ],
                      ),
                      const SizedBox(height: 12),
                      description,
                    ],
                    const SizedBox(height: 18),
                    button,
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          heading,
                          const SizedBox(height: 10),
                          description,
                          const SizedBox(height: 18),
                          button,
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    mascot,
                  ],
                ),
        ),
      );
    },
  );
}

class _SnapshotLabel extends StatelessWidget {
  const _SnapshotLabel({required this.data, required this.loading});
  final AdminDashboardData? data;
  final bool loading;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Ringkasan platform',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 4),
      Text(
        loading
            ? 'Memuat data dashboard...'
            : data == null
            ? 'Data belum tersedia'
            : 'Muat terakhir ${_date(data!.loadedAt)} · ${_time(data!.loadedAt)}',
        style: const TextStyle(fontSize: 11, color: AdminPalette.muted),
      ),
    ],
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.hint,
    required this.icon,
    required this.onTap,
    this.gold = false,
    super.key,
  });
  final String label;
  final int? value;
  final String hint;
  final IconData icon;
  final VoidCallback onTap;
  final bool gold;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: AdminPalette.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: AdminPalette.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  icon,
                  color: gold ? const Color(0xFF9B6C0B) : AdminPalette.blue,
                  size: 21,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value?.toString() ?? '—',
              style: const TextStyle(
                color: AdminPalette.navy,
                fontSize: 31,
                fontWeight: FontWeight.w800,
                height: 1.1,
                letterSpacing: -0.8,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hint,
              style: const TextStyle(
                color: AdminPalette.muted,
                fontSize: 10,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({required this.destination, required this.onTap});
  final AdminDestination destination;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: AdminPalette.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: const Color(0xFFEDF2FE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _icon(destination),
                color: AdminPalette.blue,
                size: 23,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    destination == AdminDestination.account
                        ? 'Akun admin'
                        : 'Kelola ${_label(destination).toLowerCase()}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _description(destination),
                    style: const TextStyle(
                      color: AdminPalette.muted,
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.arrow_forward_rounded,
              size: 17,
              color: AdminPalette.blue,
            ),
          ],
        ),
      ),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.subtitle});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 5),
        Text(
          subtitle!,
          style: const TextStyle(
            color: AdminPalette.muted,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    ],
  );
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.child,
    this.subtitle,
    this.action,
  });
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AdminPalette.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth < 450 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.3
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionHeading(title: title, subtitle: subtitle),
                    ?action,
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: _SectionHeading(title: title, subtitle: subtitle),
                    ),
                    const SizedBox(width: 12),
                    ?action,
                  ],
                ),
        ),
        const SizedBox(height: 18),
        child,
      ],
    ),
  );
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.course, required this.onTap});
  final Course course;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      key: ValueKey('admin-recent-course-${course.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFEDF2FE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.menu_book_outlined,
                color: AdminPalette.blue,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${course.categoryName ?? 'Tanpa kategori'}${course.createdAt == null ? '' : ' · ${_date(course.createdAt!)}'}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AdminPalette.muted,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _StatusBadge(
                    label: course.isPublished
                        ? 'Terbit'
                        : course.isDraft
                        ? 'Draf'
                        : course.status,
                    gold: course.isDraft,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Icon(
                Icons.chevron_right_rounded,
                color: AdminPalette.muted,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _UserRow extends StatelessWidget {
  const _UserRow({required this.user});
  final Student user;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFF8FAFE),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AdminPalette.border),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Avatar(name: user.fullName, size: 36),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.fullName,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                user.nim,
                style: const TextStyle(fontSize: 10, color: AdminPalette.muted),
              ),
              const SizedBox(height: 7),
              Text(
                '${user.isAdmin ? 'Admin' : 'Mahasiswa'} · ${user.isActive ? 'Aktif' : 'Nonaktif'}',
                style: const TextStyle(fontSize: 10, color: AdminPalette.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, this.gold = false});
  final String label;
  final bool gold;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: gold ? const Color(0xFFFFF3CE) : const Color(0xFFEDF2FE),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: gold ? const Color(0xFF805C10) : AdminPalette.blue,
        fontWeight: FontWeight.w700,
        fontSize: 10,
      ),
    ),
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.size, this.avatarUrl});
  final String name;
  final double size;
  final String? avatarUrl;
  @override
  Widget build(BuildContext context) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2);
    final initials = words
        .map((word) => word.characters.first)
        .join()
        .toUpperCase();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFFE8A5),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Text(
        initials.isEmpty ? 'A' : initials,
        style: TextStyle(
          color: AdminPalette.navy,
          fontSize: size * 0.34,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    final url = avatarUrl?.trim();
    if (url == null || url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.32),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.message});
  final IconData icon;
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        Icon(icon, color: const Color(0xFFA1AEC5), size: 32),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AdminPalette.muted, fontSize: 13),
        ),
      ],
    ),
  );
}

class _LoadWarning extends StatelessWidget {
  const _LoadWarning({
    required this.message,
    required this.detail,
    required this.preserved,
    required this.loading,
    required this.onRetry,
  });
  final String message;
  final String? detail;
  final bool preserved;
  final bool loading;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF7DE),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFF1D993)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message,
          style: const TextStyle(
            color: AdminPalette.navy,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          preserved
              ? 'Data sebelumnya tetap ditampilkan untuk bagian yang belum diperbarui.'
              : detail ??
                    'Coba muat ulang. Hubungi admin jika masalah berlanjut.',
          style: const TextStyle(
            color: AdminPalette.muted,
            fontSize: 12,
            height: 1.5,
          ),
        ),
        if (preserved && detail != null) ...[
          const SizedBox(height: 6),
          Text(
            detail!,
            style: const TextStyle(
              color: AdminPalette.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
        TextButton.icon(
          onPressed: loading ? null : onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}

class _HelpItem extends StatelessWidget {
  const _HelpItem(this.number, this.title, this.description);
  final String number;
  final String title;
  final String description;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        number,
        style: const TextStyle(
          color: AdminPalette.blue,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              description,
              style: const TextStyle(
                color: AdminPalette.muted,
                fontSize: 13,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _AccountAction extends StatelessWidget {
  const _AccountAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 6),
      leading: Icon(icon, color: AdminPalette.blue),
      title: Text(label, style: const TextStyle(fontSize: 14)),
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: onTap,
    ),
  );
}
