import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:intl/intl.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'dart:convert';
import '../../domain/message.dart';
import '../../../auth/data/auth_repository.dart';

class ChatVideoPlayer extends StatefulWidget {
  final String url;
  const ChatVideoPlayer({super.key, required this.url});

  @override
  State<ChatVideoPlayer> createState() => _ChatVideoPlayerState();
}

class _ChatVideoPlayerState extends State<ChatVideoPlayer> {
  late VideoPlayerController _controller;
  bool _initialized = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (mounted) setState(() => _initialized = true);
      }).catchError((e) {
        if (mounted) setState(() => _hasError = true);
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Colors.black12,
          borderRadius: BorderRadius.circular(12),
        ),
        child:
            const Center(child: Icon(Icons.error_outline, color: Colors.grey)),
      );
    }
    if (!_initialized) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Colors.black12,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: _controller.value.aspectRatio,
        child: Stack(
          alignment: Alignment.center,
          children: [
            VideoPlayer(_controller),
            GestureDetector(
              onTap: () {
                setState(() {
                  _controller.value.isPlaying
                      ? _controller.pause()
                      : _controller.play();
                });
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: const BoxDecoration(
                  color: Colors.black26,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _controller.value.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.transparent, Colors.black54],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ValueListenableBuilder(
                      valueListenable: _controller,
                      builder: (context, VideoPlayerValue value, child) {
                        return Text(
                          _formatDuration(value.position),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold),
                        );
                      },
                    ),
                    Text(
                      _formatDuration(_controller.value.duration),
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String minutes = duration.inMinutes.toString();
    String seconds =
        duration.inSeconds.remainder(60).toString().padLeft(2, "0");
    return "$minutes:$seconds";
  }
}

class AudioPlayerWidget extends ConsumerStatefulWidget {
  final String url;
  final bool isMe;
  final String senderId;
  final DateTime timestamp;

  const AudioPlayerWidget({
    super.key,
    required this.url,
    required this.isMe,
    required this.senderId,
    required this.timestamp,
  });

  @override
  ConsumerState<AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends ConsumerState<AudioPlayerWidget> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    _audioPlayer.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _audioPlayer.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _isPlaying = false);
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    if (duration.inHours > 0) {
      String hours = duration.inHours.toString();
      String minutes =
          duration.inMinutes.remainder(60).toString().padLeft(2, "0");
      String seconds =
          duration.inSeconds.remainder(60).toString().padLeft(2, "0");
      return "$hours:$minutes:$seconds";
    }
    String minutes = duration.inMinutes.toString();
    String seconds =
        duration.inSeconds.remainder(60).toString().padLeft(2, "0");
    return "$minutes:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final profileAsync = ref.watch(userProfileProvider(widget.senderId));

    final textColor = widget.isMe 
        ? Colors.white.withValues(alpha: 0.9)
        : (isDark ? const Color(0xFF8696A0) : Colors.black54);
    final secondaryTextColor = widget.isMe
        ? Colors.white.withValues(alpha: 0.7)
        : (isDark ? const Color(0xFF8696A0).withValues(alpha: 0.7) : Colors.black38);

    return Column(
      crossAxisAlignment:
          widget.isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Container(
          width: 250,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: const BoxDecoration(
            color: Colors.transparent,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () async {
                      if (_isPlaying) {
                        await _audioPlayer.pause();
                      } else {
                        await _audioPlayer.play(UrlSource(widget.url));
                      }
                      if (mounted) setState(() => _isPlaying = !_isPlaying);
                    },
                    child: Icon(
                      _isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: textColor,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: LayoutBuilder(builder: (context, constraints) {
                      final progress = _duration.inMilliseconds > 0
                          ? _position.inMilliseconds / _duration.inMilliseconds
                          : 0.0;
                      return Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          _buildWaveformBars(played: false, isDark: isDark),
                          ClipRect(
                            clipper: WaveformClipper(progress: progress),
                            child: _buildWaveformBars(
                                played: true, isDark: isDark),
                          ),
                          Positioned(
                            left: (constraints.maxWidth - 12) * progress,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: widget.isMe ? Colors.white : const Color(0xFF00A3FF),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                  const SizedBox(width: 8),
                  Stack(
                    children: [
                      profileAsync.maybeWhen(
                        data: (profile) => CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.grey[isDark ? 800 : 300],
                          backgroundImage: profile?['profile_image'] != null
                              ? CachedNetworkImageProvider(
                                  profile!['profile_image'])
                              : null,
                          child: profile?['profile_image'] == null
                              ? Icon(Icons.person,
                                  color:
                                      isDark ? Colors.white70 : Colors.black26)
                              : null,
                        ),
                        orElse: () => CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.grey[isDark ? 800 : 300],
                        ),
                      ),
                      Positioned(
                        bottom: -1,
                        left: -1,
                        child: Container(
                          padding: const EdgeInsets.all(1),
                          decoration: const BoxDecoration(
                            color: Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.mic_rounded,
                            color: widget.isMe ? Colors.white : const Color(0xFF00A3FF),
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Duration (left side)
                    Text(
                      _isPlaying
                          ? _formatDuration(_position)
                          : (_duration == Duration.zero
                              ? '0:00'
                              : _formatDuration(_duration)),
                      style: TextStyle(
                          color: secondaryTextColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w600),
                    ),
                    // Timestamp + read receipt (right side)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          DateFormat('hh:mm a')
                              .format(widget.timestamp.toLocal()),
                          style: TextStyle(
                              color: secondaryTextColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w600),
                        ),
                        if (widget.isMe) ...[
                          const SizedBox(width: 3),
                          Icon(
                            Icons.done_all_rounded,
                            size: 12,
                            color: secondaryTextColor,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWaveformBars({required bool played, required bool isDark}) {
    final heights = [
      4.0,
      8.0,
      15.0,
      22.0,
      10.0,
      6.0,
      14.0,
      18.0,
      12.0,
      24.0,
      10.0,
      8.0,
      16.0,
      20.0,
      14.0,
      18.0,
      10.0,
      6.0,
      12.0,
      4.0
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: heights
          .map((h) => Container(
                width: 2.5,
                height: h,
                decoration: BoxDecoration(
                  color: played
                      ? (widget.isMe ? Colors.white : const Color(0xFF00A3FF))
                      : (widget.isMe 
                          ? Colors.white.withValues(alpha: 0.35)
                          : (isDark ? const Color(0xFF4B5D67) : Colors.black12)),
                  borderRadius: BorderRadius.circular(1),
                ),
              ))
          .toList(),
    );
  }
}

class WaveformClipper extends CustomClipper<Rect> {
  final double progress;
  WaveformClipper({required this.progress});
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width * progress, size.height);
  @override
  bool shouldReclip(WaveformClipper oldClipper) =>
      progress != oldClipper.progress;
}

class ChatDocumentBubble extends StatelessWidget {
  final Message message;
  final bool isMe;
  final VoidCallback onOpen;
  final VoidCallback onSaveAs;

  const ChatDocumentBubble({
    super.key,
    required this.message,
    required this.isMe,
    required this.onOpen,
    required this.onSaveAs,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Try to parse metadata from message.text (JSON)
    Map<String, dynamic> metadata = {};
    try {
      if (message.text.startsWith('{')) {
        metadata = jsonDecode(message.text);
      }
    } catch (_) {}

    final fileName = metadata['name'] ?? message.fileName ?? 'document.pdf';
    final fileSize = metadata['size'] ?? 'Unknown Size';
    final pages = metadata['pages'];
    final ext = (metadata['type'] ?? (fileName.split('.').last.toUpperCase()))
        as String;

    final isPdf = ext == 'PDF';

    // Premium dark backgrounds (WhatsApp-inspired but Linka-branded)
    final bubbleDarkColor = isMe
        ? const Color(0xFF075E54)
        : (isDark ? const Color(0xFF1F2C34) : Colors.grey[100]);
    final footerActionColor = isMe
        ? const Color(0xFF043F37)
        : (isDark ? const Color(0xFF162127) : Colors.grey[200]);
    final textColor = (isMe || isDark) ? Colors.white : Colors.black87;

    return Container(
      width: 280,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: bubbleDarkColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Preview area (Generic document themed header)
          Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              color: isDark ? Colors.white12 : Colors.grey[300],
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Opacity(
                  opacity: 0.2,
                  child: Icon(
                    isPdf
                        ? Icons.picture_as_pdf_outlined
                        : Icons.description_outlined,
                    size: 70,
                    color: isDark ? Colors.white : Colors.black45,
                  ),
                ),
                if (isPdf)
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.verified_user_rounded,
                          color: Colors.amber, size: 28),
                      const SizedBox(height: 6),
                      Text(
                        'DOCUMENT PREVIEW',
                        style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: isDark ? Colors.white70 : Colors.black54,
                            letterSpacing: 2),
                      ),
                      const SizedBox(height: 2),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          fileName.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Metadata area
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isPdf
                        ? Colors.red.withValues(alpha: 0.2)
                        : Colors.blue.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isPdf
                        ? Icons.picture_as_pdf_rounded
                        : Icons.insert_drive_file_rounded,
                    color: isPdf ? Colors.redAccent : Colors.blueAccent,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${pages != null ? '$pages pages • ' : ''}$ext • $fileSize',
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.6),
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Actions row
          Container(
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: footerActionColor,
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(Icons.open_in_new_rounded, size: 14),
                    label: const Text('Open',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    style: TextButton.styleFrom(
                        foregroundColor: isMe
                            ? Colors.greenAccent
                            : (isDark ? Colors.greenAccent : Colors.green)),
                  ),
                ),
                Container(
                    width: 1,
                    height: 16,
                    color: textColor.withValues(alpha: 0.1)),
                Expanded(
                  child: TextButton.icon(
                    onPressed: onSaveAs,
                    icon: const Icon(Icons.share_rounded, size: 14),
                    label: const Text('Save as...',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    style: TextButton.styleFrom(
                        foregroundColor: isMe
                            ? Colors.blueAccent
                            : (isDark ? Colors.blueAccent : Colors.blue)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

