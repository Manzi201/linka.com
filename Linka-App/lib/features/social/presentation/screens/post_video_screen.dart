import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:uuid/uuid.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:linka_app/core/localization/app_translations.dart';
import 'package:linka_app/core/widgets/linka_back_button.dart';
import '../../data/social_repository.dart';
import '../../../../core/services/universal_storage_service.dart';

class PostVideoScreen extends ConsumerStatefulWidget {
  const PostVideoScreen({super.key});

  @override
  ConsumerState<PostVideoScreen> createState() => _PostVideoScreenState();
}

class _PostVideoScreenState extends ConsumerState<PostVideoScreen> {
  File? _mediaFile;
  final _captionController = TextEditingController();
  final _linkController = TextEditingController();
  bool _isLoading = false;
  VideoPlayerController? _videoController;
  String? _selectedSong;
  bool _isImage = false;

  final List<Map<String, String>> _mockSongs = [
    {'title': 'Chill Vibes', 'artist': 'Lofi Linka'},
    {'title': 'Energy Boost', 'artist': 'Pump Up'},
    {'title': 'Night Drive', 'artist': 'Synthwave'},
    {'title': 'Summer Hits', 'artist': 'Afrobeat'},
  ];

  String t(String key) =>
      AppTranslations.translate(ref.read(languageProvider), key);

  Future<void> _pickMedia() async {
    final theme = Theme.of(context);
    final source = await showModalBottomSheet<String>(
      context: context,
      
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 32),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t('create_video'),
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: theme.colorScheme.onSurface)),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildSourceOption(Icons.videocam_rounded, t('video_story'),
                    ImageSource.gallery, context, false), // Video from Gallery
                _buildSourceOption(
                    Icons.photo_library_rounded,
                    t('photo_story'),
                    ImageSource.gallery,
                    context,
                    true), // Image from Gallery
              ],
            ),
          ],
        ),
      ),
    );

    if (source != null) {
      final picker = ImagePicker();
      final bool isImageAction = source == 'image';

      final XFile? pickedFile = isImageAction
          ? await picker.pickImage(source: ImageSource.gallery)
          : await picker.pickVideo(
              source: ImageSource.gallery,
              maxDuration: const Duration(seconds: 35));

      if (pickedFile != null) {
        _mediaFile = File(pickedFile.path);
        _isImage = isImageAction;

        if (!isImageAction) {
          _videoController = VideoPlayerController.file(_mediaFile!)
            ..initialize().then((_) {
              setState(() {});
              _videoController!.play();
              _videoController!.setLooping(true);
            });
        } else {
          _videoController?.dispose();
          _videoController = null;
          setState(() {});
        }
      }
    }
  }

  Widget _buildSourceOption(IconData icon, String label, ImageSource source,
      BuildContext context, bool isImage) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => Navigator.pop(context, isImage ? 'image' : 'video'),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, color: theme.colorScheme.primary, size: 32),
          ),
          const SizedBox(height: 12),
          Text(label,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: theme.colorScheme.onSurface)),
        ],
      ),
    );
  }

  void _showMusicSelector() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t('add_music'),
                style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: theme.colorScheme.onSurface)),
            const SizedBox(height: 24),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: _mockSongs
                    .map((song) => ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 4),
                          leading: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF0050)
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.music_note_rounded,
                                color: Color(0xFFFF0050), size: 20),
                          ),
                          title: Text(song['title']!,
                              style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: theme.colorScheme.onSurface)),
                          subtitle: Text(song['artist']!,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.6),
                                  fontWeight: FontWeight.w600)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          onTap: () {
                            setState(() => _selectedSong = song['title']);
                            Navigator.pop(context);
                          },
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadMedia() async {
    if (_mediaFile == null || _captionController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('fill_details'))),
      );
      return;
    }

    setState(() => _isLoading = true);
    final supabase = Supabase.instance.client;
    final userId = supabase.auth.currentUser!.id;
    final videoId = const Uuid().v4();

    try {
      final ext = _isImage ? 'jpg' : 'mp4';
      final fileName = '${_isImage ? 'photo_' : 'video_'}$videoId.$ext';

      // Use UniversalStorageService for everything (Cloudflare R2 + fallback)
      final mediaUrl = await UniversalStorageService.uploadFile(
        file: _mediaFile!,
        fileName: fileName,
        bucket: 'posts',
      );

      await supabase.from('videos').insert({
        'id': videoId,
        'user_id': userId,
        'video_url': mediaUrl,
        'caption': _captionController.text.trim(),
        'link': _linkController.text.trim(),
        'thumbnail': '',
        'likes': 0,
        'views': 0,
        'comments': 0,
        'song_name': _selectedSong,
      });

      if (mounted) {
        ref.invalidate(videosListProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('post_success'))),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('${t('post_error')}: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _captionController.dispose();
    _linkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final language = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(language, key);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const LinkaBackButton(),
        title: Text(
          t('post_video'),
          style: TextStyle(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w900,
              fontSize: 16,
              letterSpacing: -0.5),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: theme.colorScheme.primary),
                  const SizedBox(height: 24),
                  Text(t('uploading_video'),
                      style: TextStyle(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6),
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('select_video'),
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: theme.colorScheme.onSurface,
                          letterSpacing: -0.2)),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () => _pickMedia(),
                    child: Container(
                      height: MediaQuery.of(context).size.height * 0.45,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.06),
                            width: 1.5),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: _mediaFile == null
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: theme.colorScheme.primary
                                          .withValues(alpha: 0.08),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.add_a_photo_rounded,
                                        size: 48,
                                        color: theme.colorScheme.primary),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    t('tap_pick_video'),
                                    style: TextStyle(
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.5),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14),
                                  ),
                                ],
                              )
                            : _isImage
                                ? Image.file(_mediaFile!,
                                    fit: BoxFit.cover,
                                    width: double.infinity,
                                    height: double.infinity)
                                : (_videoController != null &&
                                        _videoController!.value.isInitialized)
                                    ? AspectRatio(
                                        aspectRatio:
                                            _videoController!.value.aspectRatio,
                                        child: VideoPlayer(_videoController!),
                                      )
                                    : const Center(
                                        child: CircularProgressIndicator(
                                            color: Color(0xFFFF008A))),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(t('music'),
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: theme.colorScheme.onSurface,
                          letterSpacing: -0.2)),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _showMusicSelector,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 18),
                      decoration: BoxDecoration(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.05)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.music_note_rounded,
                              color: Color(0xFFFF0050)),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              _selectedSong ?? t('select_soundtrack'),
                              style: TextStyle(
                                  color: _selectedSong != null
                                      ? theme.colorScheme.onSurface
                                      : theme.colorScheme.onSurface
                                          .withValues(alpha: 0.4),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.3)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(t('details'),
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: theme.colorScheme.onSurface,
                          letterSpacing: -0.2)),
                  const SizedBox(height: 16),
                  Container(
                    decoration: BoxDecoration(
                      color:
                          theme.colorScheme.onSurface.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.06)),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    child: TextField(
                      controller: _captionController,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface),
                      maxLines: 5,
                      decoration: InputDecoration(
                        hintText: t('caption_hint'),
                        hintStyle: TextStyle(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.3)),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _linkController,
                    style: TextStyle(color: theme.colorScheme.onSurface),
                    decoration: InputDecoration(
                      hintText: t('optional_link'),
                      hintStyle: TextStyle(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.5)),
                      prefixIcon:
                          Icon(Icons.link, color: theme.colorScheme.primary),
                      filled: true,
                      fillColor: theme.colorScheme.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 16),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _uploadMedia,
                    child: Container(
                      width: double.infinity,
                      height: 64,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.colorScheme.primary,
                            theme.colorScheme.primary.withValues(alpha: 0.8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          t('share_post'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              letterSpacing: 0.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
    );
  }
}

