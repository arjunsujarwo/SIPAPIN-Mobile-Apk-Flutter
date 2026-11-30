import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.profile});
  final UserProfile profile;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  late final TextEditingController _nameController;
  Uint8List? _selectedImageBytes;
  String? _imageExtension;
  String? _imageMimeType;
  String? _errorMessage;
  bool _isLoading = false;
  bool _pickingImage = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.fullName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _hasChanges =>
      _selectedImageBytes != null ||
      _nameController.text.trim() != widget.profile.fullName;

  Future<void> _pickImage() async {
    if (_isLoading || _pickingImage) return;
    setState(() {
      _pickingImage = true;
      _errorMessage = null;
    });
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (image == null) return;
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final png =
          bytes.length >= 8 &&
          bytes[0] == 137 &&
          bytes[1] == 80 &&
          bytes[2] == 78 &&
          bytes[3] == 71;
      final jpeg =
          bytes.length >= 3 &&
          bytes[0] == 255 &&
          bytes[1] == 216 &&
          bytes[2] == 255;
      if (!png && !jpeg) {
        setState(() => _errorMessage = 'Pilih foto berformat JPG atau PNG.');
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        setState(
          () => _errorMessage =
              'Ukuran foto maksimal 5 MB. Coba foto yang lebih kecil.',
        );
        return;
      }
      setState(() {
        _selectedImageBytes = bytes;
        _imageExtension = png ? 'png' : 'jpg';
        _imageMimeType = png ? 'image/png' : 'image/jpeg';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage =
              'Galeri belum bisa dibuka. Periksa izin foto lalu coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  Future<void> _saveProfile() async {
    if (_isLoading || _pickingImage || !_formKey.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final client = Supabase.instance.client;
      final updates = <String, dynamic>{
        'full_name': _nameController.text.trim(),
      };
      if (_selectedImageBytes != null) {
        final owner = (widget.profile.id ?? widget.profile.nim).replaceAll(
          RegExp(r'[^a-zA-Z0-9_-]'),
          '_',
        );
        final path =
            'avatar_${owner}_${DateTime.now().microsecondsSinceEpoch}.$_imageExtension';
        await client.storage
            .from('avatars')
            .uploadBinary(
              path,
              _selectedImageBytes!,
              fileOptions: FileOptions(
                contentType: _imageMimeType,
                upsert: false,
              ),
            );
        updates['avatar_url'] = client.storage
            .from('avatars')
            .getPublicUrl(path);
      }
      final rows = await client.rpc(
        'update_own_profile',
        params: {
          'p_full_name': updates['full_name'],
          'p_avatar_url': updates['avatar_url'],
        },
      );
      if (rows.length != 1) throw StateError('Profile update not confirmed');
      final updatedProfile = UserProfile.fromMap(rows.single);
      if (!mounted) return;
      context.read<AuthProvider?>()?.updateProfile(updatedProfile);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil berhasil diperbarui.')),
      );
      setState(() => _isLoading = false);
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(
          () => _errorMessage = userErrorMessage(
            error,
            action: 'Menyimpan profil',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => StudentLearningTheme(
    child: PopScope(
      canPop: !_isLoading,
      child: Scaffold(
        backgroundColor: StudentPalette.background,
        appBar: AppBar(
          title: const Text('Edit Profil & Foto'),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Tunjukkan dirimu.',
                                style: TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                  color: StudentPalette.navy,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Nama dan foto ini digunakan untuk identitasmu di SIPAPIN.',
                                style: TextStyle(
                                  color: StudentPalette.muted,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 28),
                              Center(
                                child: Tooltip(
                                  message: 'Pilih foto profil',
                                  child: InkWell(
                                    onTap: _isLoading || _pickingImage
                                        ? null
                                        : _pickImage,
                                    borderRadius: BorderRadius.circular(60),
                                    child: Semantics(
                                      button: true,
                                      label: 'Ganti foto profil',
                                      child: Stack(
                                        children: [
                                          Container(
                                            width: 112,
                                            height: 112,
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: StudentPalette.gold,
                                              shape: BoxShape.circle,
                                            ),
                                            child: ClipOval(child: _photo()),
                                          ),
                                          Positioned(
                                            bottom: 0,
                                            right: 0,
                                            child: Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: const BoxDecoration(
                                                color: StudentPalette.blue,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.photo_camera_outlined,
                                                color: Colors.white,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Center(
                                child: OutlinedButton.icon(
                                  onPressed: _isLoading || _pickingImage
                                      ? null
                                      : _pickImage,
                                  icon: const Icon(
                                    Icons.image_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    _pickingImage
                                        ? 'Membuka galeri...'
                                        : 'Pilih foto',
                                  ),
                                ),
                              ),
                              const Text(
                                'JPG atau PNG, maksimal 5 MB.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: StudentPalette.muted,
                                ),
                              ),
                              if (_selectedImageBytes != null)
                                TextButton(
                                  onPressed: _isLoading
                                      ? null
                                      : () => setState(() {
                                          _selectedImageBytes = null;
                                          _imageExtension = null;
                                          _imageMimeType = null;
                                        }),
                                  child: const Text('Batalkan foto baru'),
                                ),
                              const SizedBox(height: 28),
                              TextFormField(
                                key: const ValueKey('edit-profile-name'),
                                controller: _nameController,
                                enabled: !_isLoading,
                                textCapitalization: TextCapitalization.words,
                                autofillHints: const [AutofillHints.name],
                                textInputAction: TextInputAction.done,
                                onChanged: (_) => setState(() {}),
                                onFieldSubmitted: (_) {
                                  if (_hasChanges) _saveProfile();
                                },
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                validator: (value) =>
                                    value == null || value.trim().isEmpty
                                    ? 'Nama lengkap wajib diisi.'
                                    : null,
                                decoration: const InputDecoration(
                                  labelText: 'Nama lengkap',
                                  prefixIcon: Icon(
                                    Icons.person_outline_rounded,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              TextFormField(
                                initialValue: widget.profile.nim,
                                readOnly: true,
                                decoration: const InputDecoration(
                                  labelText: 'NIM',
                                  helperText:
                                      'NIM dikelola oleh pengelola akun.',
                                  helperMaxLines: 3,
                                  prefixIcon: Icon(Icons.badge_outlined),
                                ),
                              ),
                              if (widget.profile.email?.isNotEmpty == true) ...[
                                const SizedBox(height: 18),
                                TextFormField(
                                  initialValue: widget.profile.email,
                                  readOnly: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Email akun',
                                    prefixIcon: Icon(
                                      Icons.mail_outline_rounded,
                                    ),
                                  ),
                                ),
                              ],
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
                                onPressed:
                                    _isLoading || _pickingImage || !_hasChanges
                                    ? null
                                    : _saveProfile,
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
                                      ? 'Menyimpan...'
                                      : 'Simpan perubahan',
                                ),
                              ),
                            ],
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

  Widget _photo() {
    final fallback = const ColoredBox(
      color: Color(0xFFE5EDFF),
      child: Center(
        child: Icon(Icons.person_rounded, size: 50, color: StudentPalette.navy),
      ),
    );
    if (_selectedImageBytes != null) {
      return Image.memory(
        _selectedImageBytes!,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    if (widget.profile.avatarUrl?.isNotEmpty == true) {
      return Image.network(
        widget.profile.avatarUrl!,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return fallback;
  }
}
