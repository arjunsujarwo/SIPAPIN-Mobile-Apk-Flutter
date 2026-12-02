import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../dashboard/domain/models/student_learning_data.dart';
import '../../../dashboard/presentation/providers/student_learning_provider.dart';
import '../certificate_pdf.dart';

class CertificatesScreen extends StatefulWidget {
  const CertificatesScreen({super.key});

  @override
  State<CertificatesScreen> createState() => _CertificatesScreenState();
}

class _CertificatesScreenState extends State<CertificatesScreen> {
  final Set<String> _downloadingCourseIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final learning = context.read<StudentLearningProvider>();
      if (!learning.isLoading &&
          learning.enrollments.isEmpty &&
          learning.errorMessage == null) {
        learning.loadDashboard();
      }
    });
  }

  Future<void> _downloadSummary(
    StudentCourseEnrollment course, {
    required String studentName,
    required String studentNim,
  }) async {
    if (_downloadingCourseIds.contains(course.courseId)) return;
    setState(() => _downloadingCourseIds.add(course.courseId));

    try {
      final bytes = await buildCourseSummaryPdf(
        studentName: studentName,
        studentNim: studentNim,
        courseTitle: course.courseTitle,
        courseId: course.courseId,
        exportedAt: DateTime.now(),
      );
      if (!mounted) return;
      final safeId = course.courseId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'Ringkasan_SIPAPIN_${safeId.isEmpty ? 'kursus' : safeId}.pdf',
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ringkasan belum berhasil diunduh. Silakan coba lagi.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _downloadingCourseIds.remove(course.courseId));
      }
    }
  }

  Future<void> _reloadProgress() async {
    final learning = context.read<StudentLearningProvider>();
    if (!learning.isLoading) await learning.loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthProvider?>()?.profile;
    final name = profile?.fullName.trim() ?? '';
    final nim = profile?.nim.trim() ?? '';
    final learning = context.watch<StudentLearningProvider>();
    final completedCourses = learning.enrollments
        .where((course) => course.progressPercent >= 100)
        .toList();

    return StudentLearningTheme(
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: StudentPalette.background,
          foregroundColor: StudentPalette.navy,
          title: const Text('Sertifikat Saya'),
        ),
        body: RefreshIndicator(
          onRefresh: _reloadProgress,
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(constraints.maxWidth < 600 ? 16 : 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const StudentHeroBanner(
                        eyebrow: 'JEJAK BELAJARMU',
                        title: 'Rayakan setiap kursus yang selesai.',
                        description:
                            'Sertifikat resmi belum tersedia. Kamu dapat '
                            'mengunduh ringkasan progres dari kursus yang '
                            'sudah mencapai 100% sebagai catatan belajar pribadi.',
                        mascot: StudentMascotPose.study,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Ringkasan kursus selesai',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: StudentPalette.navy,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Dokumen ini berisi nama, NIM, judul kursus, progres, '
                        'dan waktu ekspor. Bukan sertifikat resmi atau '
                        'dokumen terverifikasi.',
                        style: TextStyle(
                          color: StudentPalette.muted,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (learning.isLoading) ...[
                        const LinearProgressIndicator(),
                        const SizedBox(height: 12),
                        const Text(
                          'Memuat progres belajarmu...',
                          style: TextStyle(color: StudentPalette.muted),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (learning.errorMessage != null) ...[
                        _buildError(learning),
                        const SizedBox(height: 16),
                      ],
                      if (completedCourses.isNotEmpty)
                        ...completedCourses.map(
                          (course) => Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: _buildCourseSummary(
                              course,
                              studentName: name.isEmpty
                                  ? 'Pelajar SIPAPIN'
                                  : name,
                              studentNim: nim.isEmpty ? 'Belum tersedia' : nim,
                            ),
                          ),
                        )
                      else if (!learning.isLoading &&
                          learning.errorMessage == null)
                        _buildEmptyState(),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildError(StudentLearningProvider learning) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.cloud_off_outlined, color: StudentPalette.blue),
          const SizedBox(height: 12),
          const Text(
            'Progres belum berhasil diperbarui',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: StudentPalette.navy,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            learning.enrollments.isEmpty
                ? 'Periksa koneksi dan coba lagi untuk melihat kursus selesai.'
                : 'Daftar di bawah menampilkan data terakhir yang berhasil '
                      'dimuat. Coba lagi untuk mendapatkan progres terbaru.',
            style: const TextStyle(color: StudentPalette.muted, height: 1.5),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: learning.isLoading ? null : _reloadProgress,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );

  Widget _buildEmptyState() => Card(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xFFFFF3CE),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_stories_outlined,
              size: 36,
              color: StudentPalette.navy,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Belum ada kursus yang selesai',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: StudentPalette.navy,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Lanjutkan belajarmu hingga progres mencapai 100%. '
            'Ringkasan kursusmu akan muncul di sini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: StudentPalette.muted, height: 1.5),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Kembali ke Profil'),
          ),
        ],
      ),
    ),
  );

  Widget _buildCourseSummary(
    StudentCourseEnrollment course, {
    required String studentName,
    required String studentNim,
  }) {
    final busy = _downloadingCourseIds.contains(course.courseId);
    final category = course.categoryName?.trim() ?? '';
    return Card(
      key: ValueKey('course-summary-${course.courseId}'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stacked =
                constraints.maxWidth < 600 ||
                MediaQuery.textScalerOf(context).scale(16) > 20;
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'SELESAI Â· 100%',
                  style: TextStyle(
                    color: StudentPalette.blue,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  course.courseTitle,
                  style: const TextStyle(
                    color: StudentPalette.navy,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                if (category.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    category,
                    style: const TextStyle(color: StudentPalette.muted),
                  ),
                ],
                const SizedBox(height: 10),
                const Text(
                  'Ringkasan progres belajar Â· PDF',
                  style: TextStyle(color: StudentPalette.muted, height: 1.5),
                ),
              ],
            );
            final download = FilledButton.icon(
              key: ValueKey('download-summary-${course.courseId}'),
              onPressed: busy
                  ? null
                  : () => _downloadSummary(
                      course,
                      studentName: studentName,
                      studentNim: studentNim,
                    ),
              icon: busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_outlined, size: 20),
              label: Text(busy ? 'Menyiapkan PDF...' : 'Unduh sertifikat'),
            );
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [details, const SizedBox(height: 20), download],
              );
            }
            return Row(
              children: [
                Expanded(child: details),
                const SizedBox(width: 24),
                download,
              ],
            );
          },
        ),
      ),
    );
  }
}
