import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/branding/app_brand.dart';
import '../providers/student_provider.dart';
import '../../domain/models/student.dart';

class ManageStudentsScreen extends StatefulWidget {
  const ManageStudentsScreen({super.key});

  @override
  State<ManageStudentsScreen> createState() => _ManageStudentsScreenState();
}

class _ManageStudentsScreenState extends State<ManageStudentsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nimController = TextEditingController();
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _searchController = TextEditingController();

  bool _obscurePassword = true;
  bool _listInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!_listInitialized) {
      _listInitialized = true;
      _searchController.text = context.read<StudentProvider>().searchQuery;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<StudentProvider>().loadStudents(page: 1);
        }
      });
    }
  }

  @override
  void dispose() {
    _nimController.dispose();
    _nameController.dispose();
    _passwordController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<StudentProvider>();

    final success = await provider.createStudent(
      nim: _nimController.text.trim(),
      fullName: _nameController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) return;

    if (success) {
      _nimController.clear();
      _nameController.clear();
      _passwordController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akun mahasiswa berhasil dibuat.'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            provider.errorMessage ?? 'Gagal membuat akun mahasiswa.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _search(String value) async {
    await context.read<StudentProvider>().searchStudents(value);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<StudentProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Pengguna'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang daftar',
            onPressed: provider.isLoadingList
                ? null
                : () => provider.loadStudents(page: provider.currentPage),
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Administrasi Pengguna',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Buat akun mahasiswa dan kelola data pengguna ${AppBrand.name}.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),

              // Ringkasan jumlah pengguna.
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        size: 36,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total pengguna ditemukan',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${provider.totalStudents}',
                              style: theme.textTheme.headlineMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Form tambah pengguna.
              Text('Tambah Mahasiswa', style: theme.textTheme.titleLarge),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLabel('NIM'),
                        TextFormField(
                          controller: _nimController,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: 'Contoh: 19240029',
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'NIM wajib diisi.';
                            }
                            if (value.trim().length < 3) {
                              return 'NIM minimal 3 karakter.';
                            }
                            return null;
                          },
                          onChanged: (_) => provider.clearMessages(),
                        ),
                        const SizedBox(height: 16),
                        _buildLabel('Nama Lengkap'),
                        TextFormField(
                          controller: _nameController,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: 'Nama lengkap mahasiswa',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Nama lengkap wajib diisi.';
                            }
                            if (value.trim().length < 3) {
                              return 'Nama minimal 3 karakter.';
                            }
                            return null;
                          },
                          onChanged: (_) => provider.clearMessages(),
                        ),
                        const SizedBox(height: 16),
                        _buildLabel('Password Awal'),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            hintText: 'Minimal 8 karakter',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Tampilkan password'
                                  : 'Sembunyikan password',
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Password wajib diisi.';
                            }
                            if (value.length < 8) {
                              return 'Password minimal 8 karakter.';
                            }
                            return null;
                          },
                          onChanged: (_) => provider.clearMessages(),
                          onFieldSubmitted: (_) {
                            if (!provider.isLoading) _submitForm();
                          },
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: provider.isLoading ? null : _submitForm,
                            icon: provider.isLoading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.person_add_alt_1),
                            label: Text(
                              provider.isLoading
                                  ? 'Membuat akun...'
                                  : 'Buat Akun Mahasiswa',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Daftar pengguna.
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Daftar Pengguna',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    '${provider.totalStudents} pengguna',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Cari berdasarkan NIM atau nama...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          onPressed: () {
                            _searchController.clear();
                            _search('');
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
                onSubmitted: _search,
              ),
              const SizedBox(height: 12),
              _buildStudentList(provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStudentList(StudentProvider provider) {
    if (provider.isLoadingList && provider.students.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (provider.listErrorMessage != null && provider.students.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(Icons.error_outline, size: 40, color: Colors.red),
              const SizedBox(height: 12),
              Text(provider.listErrorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => provider.loadStudents(page: 1),
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (provider.students.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: Text('Tidak ada pengguna yang ditemukan.')),
        ),
      );
    }

    return Column(
      children: [
        if (provider.isLoadingList) const LinearProgressIndicator(),
        Card(
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('NIM')),
                DataColumn(label: Text('Nama Lengkap')),
                DataColumn(label: Text('Role')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Tanggal Dibuat')),
                DataColumn(label: Text('Aksi')),
              ],
              rows: provider.students.map(_buildStudentRow).toList(),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            Text('Halaman ${provider.currentPage} dari ${provider.totalPages}'),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Halaman sebelumnya',
                  onPressed: provider.hasPreviousPage && !provider.isLoadingList
                      ? () => provider.goToPage(provider.currentPage - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: 'Halaman berikutnya',
                  onPressed: provider.hasNextPage && !provider.isLoadingList
                      ? () => provider.goToPage(provider.currentPage + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ],
        ),
        if (provider.listErrorMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              provider.listErrorMessage!,
              style: const TextStyle(color: Colors.red),
            ),
          ),
      ],
    );
  }

  DataRow _buildStudentRow(Student student) {
    final date = student.createdAt == null
        ? '-'
        : '${student.createdAt!.day.toString().padLeft(2, '0')}/'
              '${student.createdAt!.month.toString().padLeft(2, '0')}/'
              '${student.createdAt!.year}';

    return DataRow(
      cells: [
        DataCell(Text(student.nim)),
        DataCell(Text(student.fullName)),
        DataCell(Chip(label: Text(student.isAdmin ? 'Admin' : 'Mahasiswa'))),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.circle,
                size: 10,
                color: student.isActive ? Colors.green : Colors.grey,
              ),
              const SizedBox(width: 8),
              Text(student.isActive ? 'Aktif' : 'Nonaktif'),
            ],
          ),
        ),
        DataCell(Text(date)),
        DataCell(
          student.isAdmin
              ? const Text('Dilindungi', style: TextStyle(color: Colors.grey))
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: ValueKey('edit-student-${student.id}'),
                      tooltip: 'Edit pengguna',
                      onPressed: () => _editStudent(student),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      key: ValueKey('delete-student-${student.id}'),
                      tooltip: 'Hapus pengguna',
                      onPressed: () => _deleteStudent(student),
                      icon: const Icon(Icons.delete_outline),
                    ),
                    TextButton.icon(
                      onPressed: () => _confirmStatusChange(student),
                      icon: Icon(
                        student.isActive
                            ? Icons.person_off_outlined
                            : Icons.person_outline,
                      ),
                      label: Text(
                        student.isActive ? 'Nonaktifkan' : 'Aktifkan',
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _editStudent(Student student) async {
    var name = student.fullName;
    final form = GlobalKey<FormState>();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit pengguna'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('NIM: ${student.nim}'),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('edit-student-name'),
                initialValue: name,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Nama lengkap'),
                onChanged: (value) => name = value,
                validator: (value) => (value?.trim().length ?? 0) < 2
                    ? 'Nama minimal 2 karakter.'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialogContext, name.trim());
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    await _manageStudent(action: 'edit', student: student, fullName: result);
  }

  Future<void> _deleteStudent(Student student) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus pengguna?'),
        content: Text(
          'Hapus akun ${student.fullName} (${student.nim}) secara permanen? Akun tidak dapat digunakan lagi dan progres belajar serta data terkait dapat ikut terhapus. Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus pengguna'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _manageStudent(action: 'delete', student: student);
  }

  Future<void> _manageStudent({
    required String action,
    required Student student,
    String? fullName,
  }) async {
    final provider = context.read<StudentProvider>();
    final success = await provider.manageStudent(
      action: action,
      id: student.id,
      fullName: fullName,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? (action == 'delete'
                    ? 'Pengguna berhasil dihapus.'
                    : 'Nama pengguna berhasil diperbarui.')
              : provider.errorMessage ??
                    'Permintaan belum berhasil. Coba lagi.',
        ),
      ),
    );
  }

  Future<void> _confirmStatusChange(Student student) async {
    final nextStatus = student.isActive ? 'inactive' : 'active';
    final action = student.isActive ? 'menonaktifkan' : 'mengaktifkan';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(student.isActive ? 'Nonaktifkan akun?' : 'Aktifkan akun?'),
        content: Text(
          'Apakah kamu yakin ingin $action akun '
          '${student.fullName} (${student.nim})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, lanjutkan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<StudentProvider>();

    final success = await provider.updateStudentStatus(
      nim: student.nim,
      accountStatus: nextStatus,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? provider.successMessage ?? 'Status akun berhasil diperbarui.'
              : provider.errorMessage ?? 'Gagal memperbarui status akun.',
        ),
        backgroundColor: success ? Colors.green : Colors.red,
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }
}
