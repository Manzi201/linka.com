import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../domain/video.dart';

class VideoPlayerItem extends StatefulWidget {
  final Video video;
  const VideoPlayerItem({super.key, required this.video});

  @override
  State<VideoPlayerItem> createState() => _VideoPlayerItemState();
}

class _VideoPlayerItemState extends State<VideoPlayerItem>
    with SingleTickerProviderStateMixin {
  late VideoPlayerController _controller;
  bool _initialized = false;
  bool _isLiked = false;
  late AnimationController _likeController;

  @override
  void initState() {
    super.initState();
    _likeController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _controller =
        VideoPlayerController.networkUrl(Uri.parse(widget.video.videoUrl))
          ..initialize().then((_) {
            if (mounted) {
              setState(() {
                _initialized = true;
                _controller.play();
                _controller.setLooping(true);
              });
            }
          }).catchError((error) {
            debugPrint('Video Error: $error');
          });
  }

  @override
  void dispose() {
    _controller.dispose();
    _likeController.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (!_initialized) return;
    setState(() {
      _controller.value.isPlaying ? _controller.pause() : _controller.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: _togglePlay,
        onDoubleTap: () {
          setState(() => _isLiked = true);
          _likeController.forward().then((_) => _likeController.reverse());
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_initialized)
              Center(
                child: AspectRatio(
                  aspectRatio: _controller.value.aspectRatio,
                  child: VideoPlayer(_controller),
                ),
              )
            else
              const Center(
                  child: CircularProgressIndicator(color: Colors.white)),
            if (_initialized && !_controller.value.isPlaying)
              Center(
                child: Icon(
                  Icons.play_arrow,
                  size: 80,
                  color: Colors.white.withValues(alpha: 0.5),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.5),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.5),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.2, 0.7, 1.0],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 12,
              bottom: 20,
              right: 80,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: Colors.white24,
                        backgroundImage: widget.video.thumbnail.isNotEmpty
                            ? CachedNetworkImageProvider(widget.video.thumbnail)
                            : null,
                        child: widget.video.thumbnail.isEmpty
                            ? const Icon(Icons.person,
                                size: 20, color: Colors.white)
                            : null,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '@user_${widget.video.userId.length > 5 ? widget.video.userId.substring(0, 5) : widget.video.userId}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E3A8A),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Follow',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.video.caption,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    children: [
                      Icon(Icons.music_note, color: Colors.white, size: 14),
                      SizedBox(width: 4),
                      Text(
                        'Original Sound - Linka App',
                        style: TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              right: 12,
              bottom: 40,
              child: Column(
                children: [
                  _buildAction(
                    icon: Icons.favorite,
                    label: widget.video.likes.toString(),
                    color: _isLiked ? Colors.red : Colors.white,
                    onTap: () => setState(() => _isLiked = !_isLiked),
                  ),
                  _buildAction(
                    icon: Icons.comment,
                    label: widget.video.comments.toString(),
                    onTap: () {},
                  ),
                  _buildAction(
                    icon: Icons.share,
                    label: 'Share',
                    onTap: () {},
                  ),
                  _buildAction(
                    icon: Icons.repeat,
                    label: 'Repost',
                    onTap: () {},
                  ),
                  const SizedBox(height: 20),
                  _buildMusicDisc(),
                ],
              ),
            ),
            Center(
              child: ScaleTransition(
                scale: _likeController,
                child: const Icon(Icons.favorite, color: Colors.red, size: 100),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAction({
    required IconData icon,
    required String label,
    Color color = Colors.white,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Icon(icon, color: color, size: 35),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMusicDisc() {
    return Container(
      width: 45,
      height: 45,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const SweepGradient(
          colors: [Colors.black87, Colors.grey, Colors.black87],
        ),
        border: Border.all(color: Colors.white24, width: 8),
      ),
      child: const Center(
        child: Icon(Icons.music_note, color: Colors.white, size: 15),
      ),
    );
  }
}

