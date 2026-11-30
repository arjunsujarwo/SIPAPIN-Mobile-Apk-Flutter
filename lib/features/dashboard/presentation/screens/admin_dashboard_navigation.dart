part of 'admin_dashboard_screen.dart';

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.profile,
    required this.selected,
    required this.onSelect,
    required this.onHelp,
    required this.onSignOut,
  });
  final UserProfile profile;
  final AdminDestination selected;
  final ValueChanged<AdminDestination> onSelect;
  final VoidCallback onHelp;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) => Container(
    width: 236,
    color: AdminPalette.navy,
    child: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 30, 20, 26),
            child: Row(
              children: [
                Image.asset(
                  AppBrand.mascotAsset,
                  width: 42,
                  height: 48,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppBrand.name,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 22,
                          letterSpacing: 1,
                        ),
                      ),
                      Text(
                        'ADMIN WORKSPACE',
                        style: TextStyle(
                          color: AdminPalette.gold,
                          fontSize: 9,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(14, 8, 0, 12),
                  child: Text(
                    'MENU UTAMA',
                    style: TextStyle(
                      color: Color(0xFF9FAFD0),
                      fontSize: 10,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                for (final destination in AdminDestination.values.take(4)) ...[
                  _SidebarItem(
                    destination: destination,
                    selected: selected == destination,
                    onTap: () => onSelect(destination),
                  ),
                  const SizedBox(height: 5),
                ],
                const SizedBox(height: 26),
                const Padding(
                  padding: EdgeInsets.fromLTRB(14, 0, 0, 12),
                  child: Text(
                    'PREFERENSI',
                    style: TextStyle(
                      color: Color(0xFF9FAFD0),
                      fontSize: 10,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                _SidebarItem(
                  destination: AdminDestination.account,
                  selected: selected == AdminDestination.account,
                  onTap: () => onSelect(AdminDestination.account),
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF203D77),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFF35518A)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.tips_and_updates_outlined,
                        color: AdminPalette.gold,
                        size: 24,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Ruang belajar yang lebih baik',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Mulai dari konten yang rapi dan akses yang terkelola.',
                        style: TextStyle(
                          color: Color(0xFFCAD6EF),
                          fontSize: 11,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: onHelp,
                        style: TextButton.styleFrom(
                          foregroundColor: AdminPalette.gold,
                          padding: EdgeInsets.zero,
                          alignment: Alignment.centerLeft,
                        ),
                        child: const Text('Buka panduan →'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(14, 18, 14, 18),
            padding: const EdgeInsets.only(top: 18),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFF35518A))),
            ),
            child: Row(
              children: [
                _Avatar(
                  name: profile.fullName,
                  avatarUrl: profile.avatarUrl,
                  size: 36,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text(
                        'Administrator',
                        style: TextStyle(
                          color: Color(0xFFB1C1E1),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Keluar',
                  onPressed: onSignOut,
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: Color(0xFFCAD6EF),
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });
  final AdminDestination destination;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AdminPalette.gold : Colors.transparent,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      key: ValueKey('admin-nav-${destination.name}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        child: Row(
          children: [
            Icon(
              _icon(destination, selected: selected),
              size: 21,
              color: selected ? AdminPalette.navy : const Color(0xFFCED9ED),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _label(destination),
                style: TextStyle(
                  color: selected ? AdminPalette.navy : const Color(0xFFCED9ED),
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
            if (selected)
              const Icon(
                Icons.chevron_right_rounded,
                color: AdminPalette.navy,
                size: 16,
              ),
          ],
        ),
      ),
    ),
  );
}
