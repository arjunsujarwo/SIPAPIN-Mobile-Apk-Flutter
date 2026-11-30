import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';
import 'package:provider/provider.dart';

import '../../domain/models/course.dart';
import '../providers/course_provider.dart';
import 'admin_course_content_screen.dart';

// Keep dialog-owned controllers alive until the closing animation is complete.
Future<T?> _showFormDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<T>(
    context: context,
    builder: builder,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
  );
  final result = await navigator.push(route);
  await route.completed;
  return result;
}

class ManageCoursesScreen extends StatefulWidget {
  const ManageCoursesScreen({this.initialStatus, super.key});

  final String? initialStatus;

  @override
  State<ManageCoursesScreen> createState() => _ManageCoursesScreenState();
}

class _ManageCoursesScreenState extends State<ManageCoursesScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final provider = context.read<CourseProvider>();
      provider.loadCategories();
      if (widget.initialStatus != null) {
        provider.resetFilters(status: widget.initialStatus!);
      } else {
        provider.loadCourses(resetPage: true);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Kursus')),
      body: Consumer<CourseProvider>(
        builder: (context, provider, child) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow =
                  constraints.maxWidth < 700 ||
                  MediaQuery.textScalerOf(context).scale(16) > 22;

              return CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeader(context, isNarrow),
                          const SizedBox(height: 28),
                          _buildFilters(provider, isNarrow),
                          const SizedBox(height: 16),
                          if (provider.errorMessage != null)
                            _buildError(provider),
                          if (provider.categoryErrorMessage != null)
                            _buildCategoryError(provider),
                          if (provider.isLoading && provider.courses.isNotEmpty)
                            const LinearProgressIndicator(),
                        ],
                      ),
                    ),
                  ),
                  _buildCourseList(provider, isNarrow),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    sliver: SliverToBoxAdapter(
                      child: _buildPagination(provider),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isNarrow) {
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () => _showCategoryDialog(context),
          icon: const Icon(Icons.category_outlined),
          label: const Text('Kelola Kategori'),
        ),
        FilledButton.icon(
          onPressed: () => _showCourseDialog(context),
          icon: const Icon(Icons.add),
          label: const Text('Tambah Kursus'),
        ),
      ],
    );

    if (isNarrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Manajemen Kursus',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          actions,
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: Text(
            'Manajemen Kursus',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        actions,
      ],
    );
  }

  Widget _buildFilters(CourseProvider provider, bool isNarrow) {
    final searchField = TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onSubmitted: provider.searchCourses,
      decoration: InputDecoration(
        hintText: 'Cari judul kursus...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: IconButton(
          tooltip: 'Cari',
          onPressed: () {
            provider.searchCourses(_searchController.text);
          },
          icon: const Icon(Icons.arrow_forward),
        ),
        border: const OutlineInputBorder(),
      ),
    );

    final statusFilter = DropdownButtonFormField<String>(
      key: ValueKey(provider.statusFilter),
      initialValue: provider.statusFilter,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Status',
        border: OutlineInputBorder(),
      ),
      items: const [
        DropdownMenuItem(value: '', child: Text('Semua status')),
        DropdownMenuItem(value: 'draft', child: Text('Draft')),
        DropdownMenuItem(value: 'published', child: Text('Published')),
      ],
      onChanged: (value) {
        if (value != null) {
          provider.filterByStatus(value);
        }
      },
    );

    if (isNarrow) {
      return Column(
        children: [searchField, const SizedBox(height: 12), statusFilter],
      );
    }

    return Row(
      children: [
        Expanded(flex: 3, child: searchField),
        const SizedBox(width: 12),
        Expanded(child: statusFilter),
      ],
    );
  }

  Widget _buildError(CourseProvider provider) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(child: Text(provider.errorMessage!)),
              IconButton(
                tooltip: 'Tutup pesan',
                onPressed: provider.clearError,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryError(CourseProvider provider) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(child: Text(provider.categoryErrorMessage!)),
              TextButton.icon(
                onPressed: provider.isLoadingCategories
                    ? null
                    : provider.loadCategories,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCourseList(CourseProvider provider, bool isNarrow) {
    if (provider.isLoading && provider.courses.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (provider.courses.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_outlined, size: 48),
              SizedBox(height: 12),
              Text('Belum ada kursus.'),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList.separated(
        itemCount: provider.courses.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final course = provider.courses[index];

          return _buildCourseCard(context, provider, course, isNarrow);
        },
      ),
    );
  }

  Widget _buildCourseCard(
    BuildContext context,
    CourseProvider provider,
    Course course,
    bool isNarrow,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: isNarrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCourseThumbnail(context, course),
                  const SizedBox(height: 12),
                  _buildCourseInfo(course, colorScheme),
                  const SizedBox(height: 12),
                  _buildCourseActions(context, provider, course),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCourseThumbnail(context, course),
                  const SizedBox(width: 16),
                  Expanded(child: _buildCourseInfo(course, colorScheme)),
                  _buildCourseActions(context, provider, course),
                ],
              ),
      ),
    );
  }

  Widget _buildCourseInfo(Course course, ColorScheme colorScheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          course.title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        const SizedBox(height: 6),
        Text(
          course.categoryName ?? 'Tanpa kategori',
          style: TextStyle(color: colorScheme.primary),
        ),
        if ((course.description ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            course.description!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _statusChip(course),
            Text(course.slug, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ],
    );
  }

  Widget _statusChip(Course course) {
    final isPublished = course.isPublished;

    return Chip(
      avatar: Icon(isPublished ? Icons.public : Icons.edit_note, size: 16),
      label: Text(isPublished ? 'Published' : 'Draft'),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildCourseActions(
    BuildContext context,
    CourseProvider provider,
    Course course,
  ) {
    return Wrap(
      spacing: 4,
      children: [
        IconButton(
          tooltip: 'Kelola Ruang Belajar',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AdminCourseContentScreen(course: course),
            ),
          ),
          icon: const Icon(Icons.library_add_check_outlined),
        ),
        IconButton(
          tooltip: 'Edit kursus',
          onPressed: provider.isSaving
              ? null
              : () => _showCourseDialog(context, course: course),
          icon: const Icon(Icons.edit_outlined),
        ),
        IconButton(
          tooltip: 'Hapus kursus',
          onPressed: provider.isSaving
              ? null
              : () => _confirmDelete(context, provider, course),
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    );
  }

  Widget _buildPagination(CourseProvider provider) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Text(
            'Total ${provider.totalCourses} kursus'
            '${provider.totalPages > 0 ? ' • Halaman ${provider.currentPage} dari ${provider.totalPages}' : ''}',
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Halaman sebelumnya',
                onPressed: provider.hasPreviousPage && !provider.isLoading
                    ? provider.previousPage
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Halaman berikutnya',
                onPressed: provider.hasNextPage && !provider.isLoading
                    ? provider.nextPage
                    : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showCourseDialog(BuildContext context, {Course? course}) async {
    final provider = context.read<CourseProvider>();
    final formKey = GlobalKey<FormState>();

    final titleController = TextEditingController(text: course?.title ?? '');
    final slugController = TextEditingController(text: course?.slug ?? '');
    final descriptionController = TextEditingController(
      text: course?.description ?? '',
    );

    Uint8List? selectedThumbnailBytes;
    String? selectedThumbnailName;

    String? categoryId = course?.categoryId;
    String status = course?.status ?? 'draft';

    try {
      await provider.loadCategories();

      if (!context.mounted) return;
      if (provider.categoryErrorMessage != null) return;

      await _showFormDialog<void>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: Text(course == null ? 'Tambah Kursus' : 'Edit Kursus'),
                content: SizedBox(
                  width: 480,
                  child: SingleChildScrollView(
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: titleController,
                            decoration: const InputDecoration(
                              labelText: 'Judul kursus *',
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (value) {
                              if (course == null) {
                                slugController.text = _makeSlug(value);
                              }
                            },
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Judul wajib diisi.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: slugController,
                            decoration: const InputDecoration(
                              labelText: 'Slug *',
                              helperText: 'Contoh: dasar-pemrograman-flutter',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              final slug = value?.trim() ?? '';

                              if (slug.isEmpty) {
                                return 'Slug wajib diisi.';
                              }

                              if (!RegExp(
                                r'^[a-z0-9]+(?:-[a-z0-9]+)*$',
                              ).hasMatch(slug)) {
                                return 'Gunakan huruf kecil, angka, dan tanda hubung.';
                              }

                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String?>(
                            initialValue: categoryId,
                            decoration: const InputDecoration(
                              labelText: 'Kategori',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Tanpa kategori'),
                              ),
                              ...provider.categories.map(
                                (category) => DropdownMenuItem<String?>(
                                  value: category['id'].toString(),
                                  child: Text(category['name'].toString()),
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              setDialogState(() {
                                categoryId = value;
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: descriptionController,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Deskripsi',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildThumbnailPicker(
                            context: context,
                            selectedBytes: selectedThumbnailBytes,
                            selectedName: selectedThumbnailName,
                            onSelected: (bytes, name) {
                              setDialogState(() {
                                selectedThumbnailBytes = bytes;
                                selectedThumbnailName = name;
                              });
                            },
                            onClear: () {
                              setDialogState(() {
                                selectedThumbnailBytes = null;
                                selectedThumbnailName = null;
                              });
                            },
                            isSaving: provider.isSaving,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: status,
                            decoration: const InputDecoration(
                              labelText: 'Status kursus',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'draft',
                                child: Text('Draft'),
                              ),
                              DropdownMenuItem(
                                value: 'published',
                                child: Text('Published'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setDialogState(() {
                                  status = value;
                                });
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: provider.isSaving
                        ? null
                        : () => Navigator.pop(dialogContext),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    onPressed: provider.isSaving
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) {
                              return;
                            }

                            final navigator = Navigator.of(dialogContext);
                            final messenger = ScaffoldMessenger.of(context);

                            try {
                              String? thumbnailPath = course?.thumbnailUrl;

                              if (selectedThumbnailBytes != null) {
                                thumbnailPath = await provider.uploadThumbnail(
                                  bytes: selectedThumbnailBytes!,
                                  fileName: selectedThumbnailName!,
                                );
                              }

                              final success = course == null
                                  ? await provider.createCourse(
                                      title: titleController.text.trim(),
                                      slug: slugController.text.trim(),
                                      description: descriptionController.text
                                          .trim(),
                                      categoryId: categoryId,
                                      thumbnailUrl: thumbnailPath,
                                      status: status,
                                    )
                                  : await provider.updateCourse(
                                      id: course.id,
                                      title: titleController.text.trim(),
                                      slug: slugController.text.trim(),
                                      description: descriptionController.text
                                          .trim(),
                                      categoryId: categoryId,
                                      thumbnailUrl: thumbnailPath,
                                      status: status,
                                    );

                              if (!context.mounted) return;

                              if (success) {
                                navigator.pop();
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      course == null
                                          ? 'Kursus berhasil ditambahkan.'
                                          : 'Kursus berhasil diperbarui.',
                                    ),
                                  ),
                                );
                              } else {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      provider.errorMessage ??
                                          'Gagal menyimpan kursus.',
                                    ),
                                  ),
                                );
                              }
                            } catch (error) {
                              if (!context.mounted) return;

                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    operationErrorMessage(
                                      error,
                                      action: 'Menyimpan kursus',
                                    ),
                                  ),
                                ),
                              );
                            }
                          },
                    child: Text(course == null ? 'Simpan' : 'Perbarui'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      titleController.dispose();
      slugController.dispose();
      descriptionController.dispose();
    }
  }

  Widget _buildThumbnailPicker({
    required BuildContext context,
    required Uint8List? selectedBytes,
    required String? selectedName,
    required void Function(Uint8List bytes, String name) onSelected,
    required VoidCallback onClear,
    required bool isSaving,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Thumbnail Kursus', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          height: 180,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: selectedBytes != null
              ? Image.memory(
                  selectedBytes,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Center(
                    child: Icon(Icons.broken_image_outlined, size: 40),
                  ),
                )
              : const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.image_outlined, size: 42),
                      SizedBox(height: 8),
                      Text('Belum memilih gambar baru'),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 8),
        if (selectedName != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              selectedName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      try {
                        // file_picker 13.1.0 mengembalikan List<PlatformFile>.
                        final result = await FilePicker.pickFiles(
                          type: FileType.custom,
                          allowedExtensions: ['jpg', 'jpeg', 'png'],
                        );

                        if (result.isEmpty) return;

                        final file = result.first;
                        final path = file.path;

                        if (path == null || path.isEmpty) {
                          throw Exception('Lokasi file gambar tidak tersedia.');
                        }

                        if (await File(path).length() > 5 * 1024 * 1024) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Gambar terlalu besar. Pilih gambar dengan ukuran maksimal 5 MB.',
                              ),
                            ),
                          );
                          return;
                        }
                        final bytes = await _readFileBytes(path);

                        if (bytes.length > 5 * 1024 * 1024) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Gambar terlalu besar. Pilih gambar dengan ukuran maksimal 5 MB.',
                              ),
                            ),
                          );
                          return;
                        }

                        if (!context.mounted) return;

                        onSelected(bytes, file.name);
                      } catch (error) {
                        if (!context.mounted) return;

                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              userErrorMessage(error, action: 'Memilih gambar'),
                            ),
                          ),
                        );
                      }
                    },
              icon: const Icon(Icons.image_search_outlined),
              label: const Text('Pilih Gambar'),
            ),
            if (selectedBytes != null)
              TextButton.icon(
                onPressed: isSaving ? null : onClear,
                icon: const Icon(Icons.close),
                label: const Text('Batalkan pilihan'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Format JPG, JPEG, atau PNG. Ukuran file maksimal 5 MB. '
          'Disarankan 1280 × 720 piksel (rasio 16:9); gambar dapat terpotong mengikuti ukuran kartu.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  Future<Uint8List> _readFileBytes(String path) async {
    return File(path).readAsBytes();
  }

  Future<void> _showCategoryDialog(BuildContext context) async {
    final provider = context.read<CourseProvider>();

    await provider.loadCategories();

    if (!context.mounted) return;
    if (provider.categoryErrorMessage != null) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Kelola Kategori'),
              content: SizedBox(
                width: 480,
                child: provider.categories.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Belum ada kategori.'),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: provider.categories.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final category = provider.categories[index];

                          final id = category['id'].toString();
                          final name = category['name']?.toString() ?? '';
                          final description =
                              category['description']?.toString() ?? '';

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(name),
                            subtitle: description.isEmpty
                                ? null
                                : Text(
                                    description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                            trailing: Wrap(
                              children: [
                                IconButton(
                                  tooltip: 'Edit kategori',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () async {
                                    final nameController =
                                        TextEditingController(text: name);
                                    final descriptionController =
                                        TextEditingController(
                                          text: description,
                                        );
                                    final formKey = GlobalKey<FormState>();

                                    try {
                                      final result = await _showFormDialog<bool>(
                                        context: dialogContext,
                                        builder: (editContext) {
                                          return AlertDialog(
                                            title: const Text('Edit Kategori'),
                                            content: SizedBox(
                                              width: 400,
                                              child: Form(
                                                key: formKey,
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    TextFormField(
                                                      controller:
                                                          nameController,
                                                      autofocus: true,
                                                      decoration:
                                                          const InputDecoration(
                                                            labelText:
                                                                'Nama kategori *',
                                                            border:
                                                                OutlineInputBorder(),
                                                          ),
                                                      validator: (value) {
                                                        if (value == null ||
                                                            value
                                                                .trim()
                                                                .isEmpty) {
                                                          return 'Nama kategori wajib diisi.';
                                                        }
                                                        return null;
                                                      },
                                                    ),
                                                    const SizedBox(height: 12),
                                                    TextFormField(
                                                      controller:
                                                          descriptionController,
                                                      maxLines: 3,
                                                      decoration:
                                                          const InputDecoration(
                                                            labelText:
                                                                'Deskripsi',
                                                            border:
                                                                OutlineInputBorder(),
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(
                                                  editContext,
                                                  false,
                                                ),
                                                child: const Text('Batal'),
                                              ),
                                              FilledButton(
                                                onPressed: () async {
                                                  if (!formKey.currentState!
                                                      .validate()) {
                                                    return;
                                                  }

                                                  final success = await provider
                                                      .updateCategory(
                                                        id: id,
                                                        name: nameController
                                                            .text
                                                            .trim(),
                                                        description:
                                                            descriptionController
                                                                .text
                                                                .trim(),
                                                      );

                                                  if (!editContext.mounted) {
                                                    return;
                                                  }

                                                  if (success) {
                                                    Navigator.pop(
                                                      editContext,
                                                      true,
                                                    );
                                                  } else {
                                                    ScaffoldMessenger.of(
                                                      editContext,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          provider.errorMessage ??
                                                              'Gagal memperbarui kategori.',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                },
                                                child: const Text('Simpan'),
                                              ),
                                            ],
                                          );
                                        },
                                      );

                                      if (result == true &&
                                          dialogContext.mounted) {
                                        setDialogState(() {});
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Kategori berhasil diperbarui.',
                                            ),
                                          ),
                                        );
                                      }
                                    } finally {
                                      nameController.dispose();
                                      descriptionController.dispose();
                                    }
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Hapus kategori',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () async {
                                    final confirmed = await showDialog<bool>(
                                      context: dialogContext,
                                      builder: (confirmContext) {
                                        return AlertDialog(
                                          title: const Text('Hapus kategori?'),
                                          content: Text(
                                            'Kategori "$name" akan dihapus. '
                                            'Kursus yang menggunakan kategori ini '
                                            'dapat kehilangan keterkaitan kategorinya.',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(
                                                confirmContext,
                                                false,
                                              ),
                                              child: const Text('Batal'),
                                            ),
                                            FilledButton(
                                              onPressed: () => Navigator.pop(
                                                confirmContext,
                                                true,
                                              ),
                                              child: const Text('Hapus'),
                                            ),
                                          ],
                                        );
                                      },
                                    );

                                    if (confirmed != true ||
                                        !dialogContext.mounted) {
                                      return;
                                    }

                                    final success = await provider
                                        .deleteCategory(id);

                                    if (!dialogContext.mounted) return;

                                    if (success) {
                                      setDialogState(() {});
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Kategori berhasil dihapus.',
                                          ),
                                        ),
                                      );
                                    } else {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            provider.errorMessage ??
                                                'Gagal menghapus kategori.',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Tutup'),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    final nameController = TextEditingController();
                    final descriptionController = TextEditingController();
                    final formKey = GlobalKey<FormState>();

                    try {
                      final success = await _showFormDialog<bool>(
                        context: dialogContext,
                        builder: (addContext) {
                          return AlertDialog(
                            title: const Text('Tambah Kategori'),
                            content: SizedBox(
                              width: 400,
                              child: Form(
                                key: formKey,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextFormField(
                                      controller: nameController,
                                      autofocus: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Nama kategori *',
                                        border: OutlineInputBorder(),
                                      ),
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Nama kategori wajib diisi.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: descriptionController,
                                      maxLines: 3,
                                      decoration: const InputDecoration(
                                        labelText: 'Deskripsi',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.pop(addContext, false),
                                child: const Text('Batal'),
                              ),
                              FilledButton(
                                onPressed: () async {
                                  if (!formKey.currentState!.validate()) {
                                    return;
                                  }

                                  final created = await provider.createCategory(
                                    name: nameController.text.trim(),
                                    description: descriptionController.text
                                        .trim(),
                                  );

                                  if (!addContext.mounted) return;

                                  if (created) {
                                    Navigator.pop(addContext, true);
                                  } else {
                                    ScaffoldMessenger.of(
                                      addContext,
                                    ).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          provider.errorMessage ??
                                              'Gagal menambahkan kategori.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: const Text('Simpan'),
                              ),
                            ],
                          );
                        },
                      );

                      if (success == true && dialogContext.mounted) {
                        setDialogState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Kategori berhasil ditambahkan.'),
                          ),
                        );
                      }
                    } finally {
                      nameController.dispose();
                      descriptionController.dispose();
                    }
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Kategori'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    CourseProvider provider,
    Course course,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus kursus?'),
          content: Text(
            'Kursus "${course.title}" akan dihapus. '
            'Tindakan ini tidak dapat dibatalkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final success = await provider.deleteCourse(course.id);

    if (!context.mounted) return;

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Kursus berhasil dihapus.'
              : provider.errorMessage ?? 'Kursus gagal dihapus.',
        ),
      ),
    );
  }

  String _makeSlug(String value) {
    return value
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  Widget _buildCourseThumbnail(BuildContext context, Course course) {
    final path = course.thumbnailUrl;

    return Container(
      width: 160,
      height: 100,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: path == null || path.trim().isEmpty
          ? const Icon(Icons.image_outlined, size: 36)
          : FutureBuilder<String?>(
              future: context.read<CourseProvider>().getThumbnailUrl(path),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final url = snapshot.data;

                if (url == null || url.isEmpty) {
                  return const Icon(Icons.broken_image_outlined, size: 36);
                }

                return Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Icon(Icons.broken_image_outlined, size: 36),
                    );
                  },
                );
              },
            ),
    );
  }
}
