import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../data/auth_repository.dart';
import '../../../../core/localization/app_translations.dart';
import '../../../../core/widgets/linka_back_button.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> profile;
  const EditProfileScreen({super.key, required this.profile});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _usernameController;
  late TextEditingController _fullNameController;
  late TextEditingController _bioController;
  late TextEditingController _locationController;
  late TextEditingController _specializationController;
  late TextEditingController _experienceController;
  bool _isLoading = false;
  File? _imageFile;

  @override
  void initState() {
    super.initState();
    _usernameController =
        TextEditingController(text: widget.profile['username']);
    _fullNameController =
        TextEditingController(text: widget.profile['full_name'] ?? '');
    _bioController = TextEditingController(text: widget.profile['bio'] ?? '');
    _locationController =
        TextEditingController(text: widget.profile['location'] ?? '');
    _specializationController =
        TextEditingController(text: widget.profile['specialization'] ?? '');
    _experienceController = TextEditingController(
        text: (widget.profile['experience_years'] ?? 0).toString());
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _fullNameController.dispose();
    _bioController.dispose();
    _locationController.dispose();
    _specializationController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;

      // Update basic profile info + image if picked
      await ref.read(authRepositoryProvider).updateProfile(
            username: _usernameController.text.trim(),
            fullName: _fullNameController.text.trim(),
            bio: _bioController.text.trim(),
            location: _locationController.text.trim(),
            specialization: _specializationController.text.trim(),
            experienceYears: int.tryParse(_experienceController.text) ?? 0,
            imageFile: _imageFile,
          );

      if (mounted) {
        ref.invalidate(userProfileProvider(userId));
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppTranslations.translate(
                  ref.read(languageProvider), 'profile_updated'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update profile. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentLang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(currentLang, key);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        leading: const LinkaBackButton(),
        title: Text(t('edit_profile'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        centerTitle: true,
        actions: [
          if (_isLoading)
            const Center(
                child: Padding(
                    padding: EdgeInsets.all(16.0),
                    child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))))
          else
            TextButton(
              onPressed: _updateProfile,
              child: Text(t('save'),
                  style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAvatarSection(theme),
              const SizedBox(height: 32),
              _buildField(
                  t('username'), _usernameController, t('enter_username')),
              const SizedBox(height: 16),
              _buildField(
                  t('full_name'), _fullNameController, t('enter_full_name')),
              const SizedBox(height: 16),
              _buildField(t('bio'), _bioController, t('tell_about_self'),
                  maxLines: 3),
              const SizedBox(height: 16),
              _buildField(
                  t('location'), _locationController, 'e.g. Kigali, Rwanda'),
              const SizedBox(height: 16),
              _buildField(t('work_specialization'), _specializationController,
                  'e.g. Selling houses & cars'),
              const SizedBox(height: 16),
              _buildField(
                  t('years_experience'), _experienceController, 'e.g. 5',
                  keyboardType: TextInputType.number),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatarSection(ThemeData theme) {
    final profileImage = widget.profile['profile_image'];
    return Center(
      child: Stack(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.2),
                width: 2,
              ),
            ),
            child: CircleAvatar(
              radius: 60,
              backgroundColor:
                  theme.colorScheme.onSurface.withValues(alpha: 0.1),
              backgroundImage: _imageFile != null
                  ? FileImage(_imageFile!)
                  : (profileImage != null
                      ? CachedNetworkImageProvider(profileImage)
                      : null) as ImageProvider?,
              child: _imageFile == null && profileImage == null
                  ? Icon(Icons.person,
                      size: 60,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.2))
                  : null,
            ),
          ),
          Positioned(
            bottom: 4,
            right: 4,
            child: GestureDetector(
              onTap: _pickImage,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: theme.scaffoldBackgroundColor,
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.primary.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(Icons.camera_alt_rounded,
                    color: Colors.white, size: 20),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField(
      String label, TextEditingController controller, String hint,
      {int maxLines = 1, TextInputType? keyboardType}) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.3)),
            filled: true,
            fillColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          validator: (value) =>
              value == null || value.isEmpty ? 'This field is required' : null,
        ),
      ],
    );
  }
}
