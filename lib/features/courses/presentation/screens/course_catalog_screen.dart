import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../providers/course_provider.dart';
import '../../domain/models/course.dart';
import '../../../dashboard/presentation/providers/student_learning_provider.dart';
import 'course_learning_screen.dart';

class CourseCatalogScreen extends StatefulWidget {
  const CourseCatalogScreen({
    this.showAppBar = true,
    this.onOpenCourse,
    super.key,
  });

  final bool showAppBar;
  final ValueChanged<Course>? onOpenCourse;

  @override
  State<CourseCatalogScreen> createState() => _CourseCatalogScreenState();
}

class _CourseCatalogScreenState extends State<CourseCatalogScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Map<String, ({DateTime createdAt, Future<String?> url})>
  _thumbnailUrls = {};
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final provider = context.read<CourseProvider>();

      _searchController.text = provider.search;
      provider.clearError();
      provider.loadCategories();
      provider.filterByStatus('published');
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _search(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) context.read<CourseProvider>().searchCourses(value);
    });
  }

  void _selectCategory(String categoryId) {
    _searchDebounce?.cancel();
    context.read<CourseProvider>().filterByCategory(
      categoryId,
      search: _searchController.text,
    );
  }

  void _resetFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    context.read<CourseProvider>().filterByCategory('', search: '');
    setState(() {});
  }

  void _openCourse(Course course) {
    final onOpenCourse = widget.onOpenCourse;
    if (onOpenCourse != null) {
      onOpenCourse(course);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseLearningScreen(course: course),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourseProvider>();
    final learningProvider = context.watch<StudentLearningProvider>();

    return StudentLearningTheme(
      child: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          return Scaffold(
            backgroundColor: StudentPalette.background,
            appBar: widget.showAppBar
                ? AppBar(title: const Text('Jelajah Ilmu'))
                : null,
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: RefreshIndicator(
                  onRefresh: () async {
                    _thumbnailUrls.clear();
                    await Future.wait([
                      provider.loadCategories(),
                      provider.loadCourses(),
                    ]);
                  },
                  child: CustomScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const StudentHeroBanner(
                                    eyebrow: 'JELAJAH ILMU',
                                    title: 'Temukan hal baru.',
                                    description:
                                        'Pilih topik favoritmu, ikuti kelas, dan mulai petualangan belajar.',
                                    mascot: StudentMascotPose.explore,
                                  ),
                                  const SizedBox(height: 24),
                                  Text(
                                    'Mau belajar apa hari ini?',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      color: StudentPalette.ink,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    key: const ValueKey('catalog-search'),
                                    controller: _searchController,
                                    textInputAction: TextInputAction.search,
                                    onChanged: _search,
                                    onSubmitted: (value) {
                                      _searchDebounce?.cancel();
                                      provider.searchCourses(value);
                                    },
                                    decoration: InputDecoration(
                                      labelText: 'Cari kelas',
                                      hintText: 'Cari topik atau kursus...',
                                      prefixIcon: const Icon(
                                        Icons.search_rounded,
                                        color: StudentPalette.blue,
                                      ),
                                      suffixIcon: _searchController.text.isEmpty
                                          ? null
                                          : IconButton(
                                              tooltip: 'Hapus pencarian',
                                              icon: const Icon(
                                                Icons.close_rounded,
                                              ),
                                              onPressed: () {
                                                _searchController.clear();
                                                _searchDebounce?.cancel();
                                                provider.searchCourses('');
                                                setState(() {});
                                              },
                                            ),
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(18),
                                        borderSide: const BorderSide(
                                          color: Color(0xFFDCE4F2),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(18),
                                        borderSide: const BorderSide(
                                          color: Color(0xFFDCE4F2),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  _buildCategories(provider, theme),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      if (provider.isLoading)
                        const SliverToBoxAdapter(
                          child: LinearProgressIndicator(minHeight: 2),
                        ),
                      SliverToBoxAdapter(
                        child: _buildResultsHeading(provider, theme),
                      ),
                      _buildContent(provider, learningProvider, theme),
                      if (provider.totalPages > 1)
                        SliverToBoxAdapter(child: _buildPagination(provider)),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildResultsHeading(CourseProvider provider, ThemeData theme) {
    final hasFilters =
        provider.search.isNotEmpty || provider.categoryFilter.isNotEmpty;
    final total = provider.totalCourses;
    final start = total == 0
        ? 0
        : (provider.currentPage - 1) * provider.pageSize + 1;
    final end = (provider.currentPage * provider.pageSize).clamp(0, total);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasFilters ? 'Hasil pencarianmu' : 'Kelas untuk dijelajahi',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: StudentPalette.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    provider.isLoading
                        ? 'Sedang mencari kelas...'
                        : total == 0
                        ? 'Belum ada kelas ditampilkan'
                        : 'Menampilkan $start–$end dari $total kelas',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: StudentPalette.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (hasFilters)
            TextButton(onPressed: _resetFilters, child: const Text('Reset')),
        ],
      ),
    );
  }

  Widget _buildCategories(CourseProvider provider, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.category_outlined, size: 18, color: StudentPalette.blue),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'Kategori belajar',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Semua'),
                selected: provider.categoryFilter.isEmpty,
                selectedColor: const Color(0xFFE6EEFF),
                checkmarkColor: StudentPalette.blue,
                backgroundColor: Colors.white,
                onSelected: (_) => _selectCategory(''),
              ),
              for (final category in provider.categories) ...[
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text(category['name']?.toString() ?? 'Kategori'),
                  selected:
                      provider.categoryFilter == category['id'].toString(),
                  selectedColor: const Color(0xFFE6EEFF),
                  checkmarkColor: StudentPalette.blue,
                  backgroundColor: Colors.white,
                  onSelected: (_) => _selectCategory(category['id'].toString()),
                ),
              ],
              if (provider.isLoadingCategories) ...[
                const SizedBox(width: 14),
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ],
          ),
        ),
        if (provider.categoryErrorMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  provider.categoryErrorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
                TextButton(
                  onPressed: provider.isLoadingCategories
                      ? null
                      : provider.loadCategories,
                  child: const Text('Muat ulang kategori'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPagination(CourseProvider provider) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton.outlined(
            tooltip: 'Halaman sebelumnya',
            onPressed: provider.hasPreviousPage && !provider.isLoading
                ? provider.previousPage
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Halaman ${provider.currentPage} dari ${provider.totalPages}',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 10),
          IconButton.outlined(
            tooltip: 'Halaman berikutnya',
            onPressed: provider.hasNextPage && !provider.isLoading
                ? provider.nextPage
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    CourseProvider provider,
    StudentLearningProvider learningProvider,
    ThemeData theme,
  ) {
    if (provider.isLoading && provider.courses.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (provider.errorMessage != null) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 48,
                  color: StudentPalette.blue,
                ),
                const SizedBox(height: 12),
                Text(
                  'Kelas belum berhasil dimuat',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: StudentPalette.ink,
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(provider.errorMessage!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => provider.loadCourses(resetPage: true),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final courses = provider.courses
        .where((course) => course.isPublished)
        .toList();

    if (courses.isEmpty) {
      final hasFilters =
          provider.search.isNotEmpty || provider.categoryFilter.isNotEmpty;
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const StudentMascot(pose: StudentMascotPose.study, size: 112),
                const SizedBox(height: 12),
                Text(
                  hasFilters
                      ? 'Belum ada kelas yang cocok.'
                      : 'Belum ada kursus yang tersedia.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: StudentPalette.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hasFilters
                      ? 'Coba kata kunci atau kategori lain.'
                      : 'Silakan kembali lagi nanti.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: StudentPalette.muted,
                  ),
                ),
                if (hasFilters) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _resetFilters,
                    icon: const Icon(Icons.filter_alt_off_outlined),
                    label: const Text('Reset filter'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final crossAxisCount = width >= 850
            ? 3
            : width >= 560
            ? 2
            : 1;

        return SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              mainAxisExtent:
                  370 +
                  (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(
                        0,
                        28,
                      ) *
                      5,
            ),
            itemCount: courses.length,
            itemBuilder: (context, index) {
              return _buildCourseCard(
                context,
                courses[index],
                provider,
                learningProvider,
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildCourseCard(
    BuildContext context,
    Course course,
    CourseProvider provider,
    StudentLearningProvider learningProvider,
  ) {
    final theme = Theme.of(context);
    final isEnrolled = learningProvider.isEnrolled(course.id);
    final isEnrolling = learningProvider.isEnrolling(course.id);

    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFE1E7F2)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildThumbnail(course, provider),
                Positioned(
                  left: 13,
                  bottom: 13,
                  right: 13,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        child: Text(
                          course.categoryName?.isNotEmpty == true
                              ? course.categoryName!
                              : 'Kelas pilihan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: StudentPalette.navy,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (isEnrolled)
                  Positioned(
                    right: 13,
                    top: 13,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: StudentPalette.navy,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Text(
                        'Sudah diikuti',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: StudentPalette.ink,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Text(
                      course.description?.trim().isNotEmpty == true
                          ? course.description!
                          : 'Kelas ini siap menemani langkah belajarmu berikutnya.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        backgroundColor: StudentPalette.blue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      onPressed: isEnrolled || isEnrolling
                          ? isEnrolled && !isEnrolling
                                ? () => _openCourse(course)
                                : null
                          : () async {
                              final success = await learningProvider.enroll(
                                course.id,
                              );
                              if (!context.mounted) return;

                              final error = learningProvider.errorMessage;
                              if (!success) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      error ??
                                          'Kursus gagal ditambahkan. Coba lagi.',
                                    ),
                                  ),
                                );
                                return;
                              }

                              _openCourse(course);
                            },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isEnrolling)
                            const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                                semanticsLabel: 'Menambahkan kelas',
                              ),
                            )
                          else
                            Icon(
                              isEnrolled
                                  ? Icons.play_arrow_rounded
                                  : Icons.add_rounded,
                              size: 20,
                            ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isEnrolled
                                  ? 'Lanjut belajar'
                                  : isEnrolling
                                  ? 'Menyiapkan kelas...'
                                  : 'Ikuti kelas',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnail(Course course, CourseProvider provider) {
    final path = course.thumbnailUrl;

    if (path == null || path.trim().isEmpty) {
      return StudentCourseVisual(
        categoryName: course.categoryName,
        title: course.title,
      );
    }

    final cached = _thumbnailUrls[path];
    if (cached == null ||
        DateTime.now().difference(cached.createdAt) >=
            const Duration(minutes: 45)) {
      _thumbnailUrls[path] = (
        createdAt: DateTime.now(),
        url: provider.getThumbnailUrl(path),
      );
    }

    return FutureBuilder<String?>(
      future: _thumbnailUrls[path]!.url,
      builder: (context, snapshot) {
        return StudentCourseVisual(
          categoryName: course.categoryName,
          title: course.title,
          thumbnailUrl: snapshot.data,
        );
      },
    );
  }
}
