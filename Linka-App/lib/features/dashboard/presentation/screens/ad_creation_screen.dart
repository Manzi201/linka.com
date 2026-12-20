import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import '../../data/dashboard_repository.dart';
import '../../../../core/widgets/linka_back_button.dart';
import '../../../../core/widgets/linka_dropdown.dart';
import '../../../../core/theme/theme_provider.dart';

class AdCreationScreen extends ConsumerStatefulWidget {
  const AdCreationScreen({super.key});

  @override
  ConsumerState<AdCreationScreen> createState() => _AdCreationScreenState();
}

class _AdCreationScreenState extends ConsumerState<AdCreationScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _typingTextController = TextEditingController();
  final _externalUrlController = TextEditingController();
  final _budgetController = TextEditingController(text: '5000');

  String _selectedDuration = '1 Week';
  final List<String> _durations = ['1 Day', '1 Week', '1 Month'];
  bool _isLoading = false;
  File? _logoFile;
  File? _mediaFile;
  final List<File> _mediaFiles = [];
  bool _isVideo = false;
  final _picker = ImagePicker();
  final _supabase = Supabase.instance.client;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseController =
        AnimationController(vsync: this, duration: const Duration(seconds: 2))
          ..repeat(reverse: true);
    _pulseAnim = Tween(begin: 0.95, end: 1.0).animate(
        CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _typingTextController.dispose();
    _externalUrlController.dispose();
    _budgetController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _pickMedia() async {
    if (_isVideo) {
      final XFile? pickedFile = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 30),
      );
      if (pickedFile != null) {
        setState(() {
          _mediaFile = File(pickedFile.path);
          _mediaFiles.clear();
        });
      }
      return;
    }

    final pickedFiles = await _picker.pickMultiImage(
      imageQuality: 85,
    );
    if (pickedFiles.isNotEmpty) {
      setState(() {
        _mediaFiles
          ..clear()
          ..addAll(pickedFiles.map((file) => File(file.path)).take(10));
        _mediaFile = _mediaFiles.first;
      });
    }
  }

  Future<void> _pickLogo() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() => _logoFile = File(pickedFile.path));
    }
  }

  Future<String?> _uploadFile(File file, String folder) async {
    try {
      final extension = file.path.split('.').last.toLowerCase();
      final fileName = '${const Uuid().v4()}.$extension';
      final path = '$folder/$fileName';
      await _supabase.storage.from('ads').upload(
            path,
            file,
            fileOptions: const FileOptions(upsert: true),
          );
      return _supabase.storage.from('ads').getPublicUrl(path);
    } catch (e) {
      debugPrint('Upload error: $e');
      return null;
    }
  }

  Future<void> _submitAd() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isVideo ? _mediaFile == null : _mediaFiles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload your ad photo(s) or video first.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      String? logoUrl;
      if (_logoFile != null) {
        logoUrl = await _uploadFile(_logoFile!, 'logos');
      }

      final folder = _isVideo ? 'videos' : 'banners';
      final mediaUrls = <String>[];
      if (_isVideo) {
        final mediaUrl = await _uploadFile(_mediaFile!, folder);
        if (mediaUrl == null) throw 'Upload failed. Please try again.';
        mediaUrls.add(mediaUrl);
      } else {
        for (final file in _mediaFiles) {
          final mediaUrl = await _uploadFile(file, folder);
          if (mediaUrl == null) throw 'One or more photo uploads failed.';
          mediaUrls.add(mediaUrl);
        }
      }

      final repo = ref.read(dashboardRepositoryProvider);
      final isAdmin = ref.read(sellerStatsProvider).value?.role == 'admin';

      await repo.createAd(
        title: _titleController.text.trim(),
        typingText: _typingTextController.text.trim(),
        mediaUrls: mediaUrls,
        logoUrl: logoUrl ?? '',
        externalUrl: _externalUrlController.text.trim(),
        type: _isVideo ? 'video' : 'image',
        budget: double.tryParse(_budgetController.text) ?? 5000,
        isAdmin: isAdmin,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('Ad submitted for review!',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            backgroundColor: Colors.green.shade600,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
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
    final isDark = theme.brightness == Brightness.dark;
    final accent = ref.watch(accentColorProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: _isLoading
          ? _buildLoadingOverlay(isDark)
          : CustomScrollView(
              slivers: [
                _buildSliverAppBar(theme, isDark),
                SliverToBoxAdapter(
                  child: LinkaBackground(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildSectionHeader('1', 'Campaign Details',
                                Icons.campaign_rounded, accent),
                            const SizedBox(height: 16),
                            _buildTextField(
                              label: 'Campaign Title',
                              controller: _titleController,
                              hint: 'e.g. Linka Business Promotion',
                              icon: Icons.title_rounded,
                              validator: (v) => v!.isEmpty ? 'Required' : null,
                              theme: theme,
                              isDark: isDark,
                              accent: accent,
                            ),
                            const SizedBox(height: 16),
                            _buildTextField(
                              label: 'Promo Message (shown in chats)',
                              controller: _typingTextController,
                              hint:
                                  'e.g. Get 50% off on all products this week! Visit our store.',
                              icon: Icons.chat_bubble_outline_rounded,
                              maxLines: 3,
                              validator: (v) => v!.isEmpty ? 'Required' : null,
                              theme: theme,
                              isDark: isDark,
                              accent: accent,
                            ),
                            const SizedBox(height: 32),
                            _buildSectionHeader('2', 'Content Type',
                                Icons.perm_media_rounded, accent),
                            const SizedBox(height: 16),
                            _buildTypeSelector(theme, isDark, accent),
                            const SizedBox(height: 32),
                            _buildSectionHeader('3', 'Media Upload',
                                Icons.cloud_upload_rounded, accent),
                            const SizedBox(height: 16),
                            _buildMediaPicker(
                              label: _isVideo
                                  ? 'Ad Video (max 30 seconds)'
                                  : _mediaFiles.isEmpty
                                      ? 'Advertisement Portrait Photos'
                                      : '${_mediaFiles.length} Advertisement Photos Selected',
                              file: _mediaFile,
                              isVideo: _isVideo,
                              onTap: _pickMedia,
                              theme: theme,
                              isDark: isDark,
                              required: true,
                              accent: accent,
                            ),
                            const SizedBox(height: 16),
                            _buildMediaPicker(
                              label: 'Business Logo (Optional)',
                              file: _logoFile,
                              isVideo: false,
                              onTap: _pickLogo,
                              theme: theme,
                              isDark: isDark,
                              required: false,
                              accent: accent,
                            ),
                            const SizedBox(height: 32),
                            _buildSectionHeader('4', 'Campaign Settings',
                                Icons.settings_rounded, accent),
                            const SizedBox(height: 16),
                            _buildTextField(
                              label: 'Target URL',
                              controller: _externalUrlController,
                              hint: 'https://linka.rw/promo',
                              icon: Icons.link_rounded,
                              validator: (v) => v!.isEmpty ? 'Required' : null,
                              theme: theme,
                              isDark: isDark,
                              accent: accent,
                            ),
                            const SizedBox(height: 16),
                            _buildTextField(
                              label: 'Campaign Budget (RWF)',
                              controller: _budgetController,
                              hint: 'Minimum 5,000 RWF',
                              icon: Icons.payments_rounded,
                              keyboardType: TextInputType.number,
                              validator: (v) {
                                if (v!.isEmpty) return 'Required';
                                final val = double.tryParse(v);
                                if (val == null) return 'Invalid amount';
                                if (val < 5000) return 'Minimum is 5,000 RWF';
                                return null;
                              },
                              theme: theme,
                              isDark: isDark,
                              accent: accent,
                            ),
                            const SizedBox(height: 16),
                            _buildDurationSelector(theme, isDark, accent),
                            const SizedBox(height: 48),
                            _buildSubmitButton(accent),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSliverAppBar(ThemeData theme, bool isDark) {
    return SliverAppBar(
      expandedHeight: 180,
      pinned: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      leading: const LinkaBackButton(),
      centerTitle: true,
      title: const Text('New Advertisement',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFFF008A), Color(0xFF7C3AED), Color(0xFF007AFF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              // Decorative circles
              Positioned(
                top: -40,
                right: -20,
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.07),
                  ),
                ),
              ),
              Positioned(
                bottom: -30,
                left: -10,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.07),
                  ),
                ),
              ),
              const Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '📣 Promote Your Business',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Reach thousands of Linka users instantly',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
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
    );
  }

  Widget _buildSectionHeader(
      String step, String title, IconData icon, Color accent) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent, Color.lerp(accent, Colors.purple, 0.4)!],
            ),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(step,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 13)),
          ),
        ),
        const SizedBox(width: 10),
        Icon(icon, size: 18, color: accent),
        const SizedBox(width: 8),
        Text(title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
      ],
    );
  }

  Widget _buildTypeSelector(ThemeData theme, bool isDark, Color accent) {
    return Row(
      children: [
        _buildTypeCard(
          label: 'Image Ad',
          emoji: '🖼️',
          desc: 'Static banner displayed to users',
          selected: !_isVideo,
          onTap: () => setState(() => _isVideo = false),
          isDark: isDark,
          accent: accent,
        ),
        const SizedBox(width: 12),
        _buildTypeCard(
          label: 'Video Ad',
          emoji: '🎬',
          desc: 'Engaging 30s video with reward',
          selected: _isVideo,
          onTap: () => setState(() => _isVideo = true),
          isDark: isDark,
          accent: accent,
        ),
      ],
    );
  }

  Widget _buildTypeCard({
    required String label,
    required String emoji,
    required String desc,
    required bool selected,
    required VoidCallback onTap,
    required bool isDark,
    required Color accent,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    colors: [accent, Color.lerp(accent, Colors.purple, 0.4)!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: selected
                ? null
                : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color:
                  selected ? Colors.transparent : Colors.grey.withOpacity(0.15),
              width: 1.5,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withOpacity(0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    )
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(height: 8),
              Text(label,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: selected ? Colors.white : null,
                  )),
              const SizedBox(height: 4),
              Text(desc,
                  style: TextStyle(
                    fontSize: 11,
                    color: selected ? Colors.white70 : Colors.grey,
                  )),
              if (selected) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('✓ Selected',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaPicker({
    required String label,
    required File? file,
    required bool isVideo,
    required VoidCallback onTap,
    required ThemeData theme,
    required bool isDark,
    required bool required,
    required Color accent,
  }) {
    final hasFile = file != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
            if (required) ...[
              const SizedBox(width: 4),
              Text('*',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w900)),
            ],
          ],
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: hasFile ? 180 : 130,
            width: double.infinity,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: hasFile
                    ? accent.withOpacity(0.5)
                    : Colors.grey.withOpacity(0.2),
                width: hasFile ? 2 : 1,
              ),
              image: (hasFile && !isVideo)
                  ? DecorationImage(image: FileImage(file), fit: BoxFit.cover)
                  : null,
            ),
            child: hasFile
                ? (isVideo
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.amber.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.video_file_rounded,
                                  size: 44, color: Colors.amber),
                            ),
                            const SizedBox(height: 10),
                            const Text('Video Ready to Upload',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 13)),
                            const SizedBox(height: 4),
                            TextButton.icon(
                              onPressed: onTap,
                              icon: const Icon(Icons.refresh_rounded, size: 14),
                              label: const Text('Change Video',
                                  style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      )
                    : Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              color: Colors.black26,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: GestureDetector(
                              onTap: onTap,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.edit_rounded,
                                        color: Colors.white, size: 12),
                                    SizedBox(width: 4),
                                    Text('Change',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ))
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ScaleTransition(
                        scale: _pulseAnim,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: accent.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isVideo
                                ? Icons.video_library_rounded
                                : Icons.add_photo_alternate_rounded,
                            size: 32,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Tap to upload ${isVideo ? 'video' : 'image'}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isVideo
                            ? 'MP4 · MOV · Max 30 seconds'
                            : 'JPG · PNG · High resolution preferred',
                        style:
                            const TextStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildDurationSelector(ThemeData theme, bool isDark, Color accent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Campaign Duration',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 10),
        LinkaDropdown<String>(
          value: _selectedDuration,
          items: _durations,
          itemLabel: (d) => d,
          onChanged: (v) => setState(() => _selectedDuration = v!),
          prefixIcon: Icons.timer_rounded,
        ),
      ],
    );
  }

  Widget _buildSubmitButton(Color accent) {
    return Container(
      width: double.infinity,
      height: 58,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [accent, Color.lerp(accent, Colors.purple, 0.4)!],
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: _submitAd,
        icon: const Icon(Icons.send_rounded, color: Colors.white),
        label: const Text('Submit for Review',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900)),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
    );
  }

  Widget _buildLoadingOverlay(bool isDark) {
    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF060817) : const Color(0xFFF8FAFC),
      body: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF008A)),
              strokeWidth: 3,
            ),
            SizedBox(height: 24),
            Text(
              'Uploading your ad...',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            SizedBox(height: 8),
            Text(
              'This may take a moment',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
    required ThemeData theme,
    required bool isDark,
    required Color accent,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.onSurface),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                TextStyle(color: Colors.grey.withOpacity(0.5), fontSize: 13),
            prefixIcon: Icon(icon, color: accent.withOpacity(0.7), size: 20),
            filled: true,
            fillColor:
                isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: accent.withOpacity(0.1), width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: accent, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
            contentPadding: EdgeInsets.symmetric(
                horizontal: 16, vertical: maxLines > 1 ? 14 : 0),
          ),
        ),
      ],
    );
  }
}

