import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../domain/programming_program.dart';
import 'arena_repository.dart';
import '../widgets/arena_branding.dart';

part 'programming_mission_editor.dart';

const _ink = StudentPalette.navy;
const _blue = StudentPalette.blue;
const _gold = Color(0xFFFFD66D);
const _background = Color(0xFFF3F6FC);
const _border = Color(0xFFE0E7F5);
const _muted = Color(0xFF66718A);
const _success = Color(0xFF14835D);

class ProgrammingMissionAdminScreen extends StatefulWidget {
  const ProgrammingMissionAdminScreen({this.repository, super.key});

  final ArenaRepository? repository;

  @override
  State<ProgrammingMissionAdminScreen> createState() =>
      _ProgrammingMissionAdminScreenState();
}

class _ProgrammingMissionAdminScreenState
    extends State<ProgrammingMissionAdminScreen> {
  late final ArenaRepository _repository =
      widget.repository ?? ArenaRepository(Supabase.instance.client);

  late Future<List<ArenaMission>> _future = _repository.missions(admin: true);
  final _failedDrafts = <String?, ArenaMission>{};
  static const _maxFailedDrafts = 8;

  void _refresh() {
    if (!mounted) return;

    setState(() {
      _future = _repository.missions(admin: true);
    });
  }

  Future<void> _edit([ArenaMission? mission]) async {
    if (!mounted) return;

    final draftKey = mission?.id;
    final creating = mission == null;
    final result = await showDialog<ArenaMission>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _MissionEditor(
          initial: _failedDrafts[draftKey] ?? mission,
          creating: creating,
        );
      },
    );

    if (result == null || !mounted) return;

    try {
      await _repository.saveMission(result, creating: creating);
      _failedDrafts.remove(draftKey);

      if (!mounted) return;

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mission == null
                ? 'Mission berhasil dibuat.'
                : 'Mission berhasil diperbarui.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      _failedDrafts.remove(draftKey);
      _failedDrafts[draftKey] = result;
      if (_failedDrafts.length > _maxFailedDrafts) {
        _failedDrafts.remove(_failedDrafts.keys.first);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userErrorMessage(error, action: 'Menyimpan misi')),
          action: SnackBarAction(
            label: 'Coba lagi',
            onPressed: () {
              _edit(mission);
            },
          ),
        ),
      );
    }
  }

  Future<void> _remove(ArenaMission mission) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus mission?'),
          content: Text(
            'Mission "${mission.title}" akan dihapus.\n\n'
            'Progress mahasiswa yang berkaitan juga dapat ikut terhapus.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await _repository.deleteMission(mission.id);
      _failedDrafts.remove(mission.id);

      if (!mounted) return;

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mission berhasil dihapus.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userErrorMessage(error, action: 'Menghapus misi')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      StudentLearningTheme(child: Builder(builder: _buildAdmin));

  Widget _buildAdmin(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Programming Lab',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
            Text(
              'Kelola mission coding',
              style: TextStyle(color: _muted, fontSize: 10),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _border),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _blue,
        foregroundColor: Colors.white,
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Mission'),
      ),
      body: FutureBuilder<List<ArenaMission>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(color: _blue));
          }

          if (snapshot.hasError) {
            return _ErrorState(
              message: userErrorMessage(snapshot.error!, action: 'Memuat misi'),
              onRetry: _refresh,
            );
          }

          final missions = snapshot.data ?? [];

          if (missions.isEmpty) {
            return _EmptyState(onCreate: () => _edit());
          }

          final publishedCount = missions
              .where((mission) => mission.published)
              .length;

          return LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 650;

              final columns = constraints.maxWidth >= 1100
                  ? 3
                  : constraints.maxWidth >= 700
                  ? 2
                  : 1;

              return RefreshIndicator(
                onRefresh: () async {
                  _refresh();
                  await _future;
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.all(compact ? 16 : 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(
                            missionCount: missions.length,
                            publishedCount: publishedCount,
                          ),
                          const SizedBox(height: 24),
                          const Text(
                            'Daftar Mission',
                            style: TextStyle(
                              color: _ink,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Kelola level, board, blok, penghalang, collectible, aturan program, XP, dan publikasi.',
                            style: TextStyle(color: _muted, fontSize: 12),
                          ),
                          const SizedBox(height: 16),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final cardWidth =
                                  (constraints.maxWidth - (columns - 1) * 14) /
                                  columns;
                              return Wrap(
                                spacing: 14,
                                runSpacing: 14,
                                children: [
                                  for (final mission in missions)
                                    SizedBox(
                                      width: cardWidth,
                                      child: _MissionCard(
                                        mission: mission,
                                        onEdit: () {
                                          _edit(mission);
                                        },
                                        onDelete: () {
                                          _remove(mission);
                                        },
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 90),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHeader({
    required int missionCount,
    required int publishedCount,
  }) {
    final draftCount = missionCount - publishedCount;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF152C62), Color(0xFF245B9E)],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.code_rounded, color: _gold, size: 42),
              Spacer(),
              ArenaMascot(categoryId: 'programming', size: 76),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Programming Mission Manager',
            style: TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'Buat dan kelola Programming Lab secara visual tanpa harus mengubah source code.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              height: 1.5,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _statPill(Icons.extension_rounded, '$missionCount Mission'),
              _statPill(Icons.public_rounded, '$publishedCount Published'),
              _statPill(Icons.edit_note_rounded, '$draftCount Draft'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionCard extends StatelessWidget {
  const _MissionCard({
    required this.mission,
    required this.onEdit,
    required this.onDelete,
  });

  final ArenaMission mission;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                    color: _blue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.extension_rounded, color: _blue),
                ),
                const Spacer(),
                _PublishBadge(published: mission.published),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Level ${mission.level}',
              style: const TextStyle(
                color: _blue,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              mission.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _ink,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              mission.description.trim().isEmpty
                  ? 'Belum ada deskripsi mission.'
                  : mission.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _muted, fontSize: 11, height: 1.4),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _MiniBadge(
                  Icons.grid_4x4_rounded,
                  '${mission.size}×${mission.boardHeight ?? mission.size}',
                ),
                _MiniBadge(Icons.stars_rounded, '${mission.xp} XP'),
                _MiniBadge(
                  Icons.extension_rounded,
                  '${mission.allowedBlocks.length} blok',
                ),
                _MiniBadge(
                  Icons.block_rounded,
                  '${mission.obstacles.length} obstacle',
                ),
                _MiniBadge(
                  Icons.auto_awesome_rounded,
                  '${mission.collectibles.length} item',
                ),
                _MiniBadge(Icons.rule_rounded, 'Max ${mission.maxBlocks}'),
              ],
            ),
            const SizedBox(height: 13),
            const Divider(height: 1, color: _border),
            const SizedBox(height: 7),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_rounded, size: 17),
                    label: const Text('Edit Mission'),
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus mission',
                  color: Colors.red.shade700,
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PublishBadge extends StatelessWidget {
  const _PublishBadge({required this.published});

  final bool published;

  @override
  Widget build(BuildContext context) {
    final color = published ? _success : _muted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            published ? 'Published' : 'Draft',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _muted),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: _muted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 50, color: _muted),
            const SizedBox(height: 12),
            const Text(
              'Gagal memuat mission',
              style: TextStyle(
                color: _ink,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.extension_off_rounded, color: _muted, size: 52),
            const SizedBox(height: 14),
            const Text(
              'Belum ada mission',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Buat Programming Mission pertama.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Mission'),
            ),
          ],
        ),
      ),
    );
  }
}
