import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/widgets/student_learning_ui.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _errorMessage;

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _newPasswordController.text),
      );
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kata sandi berhasil diperbarui.')),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = userErrorMessage(error, action: 'Mengubah kata sandi'));
      }
    } finally {
      if (mounted && _isLoading) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => StudentLearningTheme(
    child: PopScope(
      canPop: !_isLoading,
      child: Scaffold(
        backgroundColor: StudentPalette.background,
        appBar: AppBar(
          title: const Text('Keamanan & Kata Sandi'),
          backgroundColor: Colors.white,
        ),
        body: LayoutBuilder(
          builder: (context, space) {
            final compact = space.maxWidth < 600;
            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.all(compact ? 16 : 28),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: EdgeInsets.all(compact ? 20 : 32),
                        child: Form(
                          key: _formKey,
                          child: AutofillGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF0C4),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: const Icon(
                                      Icons.lock_outline_rounded,
                                      color: StudentPalette.navy,
                                      size: 30,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                const Text(
                                  'Jaga akses akunmu.',
                                  style: TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w800,
                                    color: StudentPalette.navy,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Buat kata sandi baru minimal 6 karakter. Gunakan kombinasi yang berbeda dari akun lain.',
                                  style: TextStyle(
                                    color: StudentPalette.muted,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 28),
                                TextFormField(
                                  key: const ValueKey('new-password'),
                                  controller: _newPasswordController,
                                  enabled: !_isLoading,
                                  obscureText: _obscureNew,
                                  enableSuggestions: false,
                                  autocorrect: false,
                                  autofillHints: const [
                                    AutofillHints.newPassword,
                                  ],
                                  textInputAction: TextInputAction.next,
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Kata sandi baru wajib diisi.';
                                    }
                                    if (value.length < 6) {
                                      return 'Gunakan minimal 6 karakter.';
                                    }
                                    return null;
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Kata sandi baru',
                                    helperText: 'Minimal 6 karakter.',
                                    prefixIcon: const Icon(
                                      Icons.lock_outline_rounded,
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: _obscureNew
                                          ? 'Tampilkan kata sandi baru'
                                          : 'Sembunyikan kata sandi baru',
                                      onPressed: _isLoading
                                          ? null
                                          : () => setState(
                                              () => _obscureNew = !_obscureNew,
                                            ),
                                      icon: Icon(
                                        _obscureNew
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 22),
                                TextFormField(
                                  key: const ValueKey('confirm-password'),
                                  controller: _confirmPasswordController,
                                  enabled: !_isLoading,
                                  obscureText: _obscureConfirm,
                                  enableSuggestions: false,
                                  autocorrect: false,
                                  autofillHints: const [
                                    AutofillHints.newPassword,
                                  ],
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _updatePassword(),
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Ulangi kata sandi barumu.';
                                    }
                                    if (value != _newPasswordController.text) {
                                      return 'Kedua kata sandi belum sama.';
                                    }
                                    return null;
                                  },
                                  decoration: InputDecoration(
                                    labelText: 'Konfirmasi kata sandi',
                                    prefixIcon: const Icon(
                                      Icons.check_circle_outline_rounded,
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: _obscureConfirm
                                          ? 'Tampilkan konfirmasi kata sandi'
                                          : 'Sembunyikan konfirmasi kata sandi',
                                      onPressed: _isLoading
                                          ? null
                                          : () => setState(
                                              () => _obscureConfirm =
                                                  !_obscureConfirm,
                                            ),
                                      icon: Icon(
                                        _obscureConfirm
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                                if (_errorMessage != null) ...[
                                  const SizedBox(height: 20),
                                  Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      _errorMessage!,
                                      style: const TextStyle(
                                        color: Color(0xFFB42318),
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 28),
                                FilledButton.icon(
                                  onPressed: _isLoading
                                      ? null
                                      : _updatePassword,
                                  icon: _isLoading
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.check_rounded),
                                  label: Text(
                                    _isLoading
                                        ? 'Memperbarui...'
                                        : 'Perbarui kata sandi',
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Jangan bagikan kata sandimu kepada siapa pun.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: StudentPalette.muted,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
