import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';
import '../../data/story_provider.dart';
import '../../data/social_repository.dart';
import '../../../../features/auth/data/auth_repository.dart';
import 'user_profile_view_screen.dart';
import '../../../chat/data/chat_repository.dart';

class StoryViewerScreen extends ConsumerStatefulWidget {
  final List<List<Story>> storyGroups;
  final int initialGroupIndex;

  const StoryViewerScreen({
    super.key,
    required this.storyGroups,
    required this.initialGroupIndex,
  });

  @override
  ConsumerState<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends ConsumerState<StoryViewerScreen>
    with SingleTickerProviderStateMixin {
  late List<Story> _allStories;
  int _globalIndex = 0;
  late PageController _pageController;
  final TextEditingController _replyController = TextEditingController();
  late AnimationController _progressController;

  int _currentStoryIndexInGroup = 0;
  List<Story> _currentGroup = [];
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    _allStories = widget.storyGroups.expand((x) => x).toList();

    _replyController.addListener(() {
      if (mounted) {
        final isTyping = _replyController.text.trim().isNotEmpty;
        if (_isTyping != isTyping) {
          setState(() {
            _isTyping = isTyping;
          });
        }
      }
    });

    int initialGlobalIndex = 0;
    for (int i = 0; i < widget.initialGroupIndex; i++) {
      initialGlobalIndex += widget.storyGroups[i].length;
    }
    _globalIndex = initialGlobalIndex;

    _pageController = PageController(initialPage: _globalIndex);

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
    _progressController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _nextStory();
      }
    });

    _calculateIndices();
    _startTimer();
  }

  void _nextStory() {
    if (!mounted) return;
    if (_globalIndex < _allStories.length - 1) {
      _pageController.nextPage(
          duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } else {
      Navigator.maybePop(context);
    }
  }

  void _calculateIndices() {
    int parsed = 0;
    for (int i = 0; i < widget.storyGroups.length; i++) {
      var group = widget.storyGroups[i];
      if (_globalIndex >= parsed && _globalIndex < parsed + group.length) {
        _currentStoryIndexInGroup = _globalIndex - parsed;
        _currentGroup = group;
        break;
      }
      parsed += group.length;
    }
  }

  void _startTimer({Duration duration = const Duration(seconds: 5)}) {
    if (!mounted) return;
    _progressController.duration = duration;
    _progressController.forward(from: 0.0);
  }

  void _pauseTimer() {
    if (!mounted) return;
    _progressController.stop();
  }

  void _resumeTimer() {
    if (!mounted) return;
    _progressController.forward();
  }

  @override
  void dispose() {
    _progressController.dispose();
    _pageController.dispose();
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _deleteStory(String storyId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Story?'),
        content: const Text('This story will be removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(storyProvider.notifier).deleteStory(storyId);
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Story deleted')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed to delete story: $e')));
        }
      }
    }
  }

  String _getTimeSince(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime).abs();
    if (diff.inDays > 0) return '${diff.inDays}d';
    if (diff.inHours > 0) return '${diff.inHours}h';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m';
    if (diff.inSeconds > 5) return '${diff.inSeconds}s';
    return 'now';
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;

    if (_allStories.isEmpty) {
      return Scaffold(
          backgroundColor: Colors.black,
          body: Center(
              child: IconButton(
            icon: const Icon(Icons.close, color: Colors.white, size: 30),
            onPressed: () => Navigator.pop(context),
          )));
    }

    final currentStory = _allStories[_globalIndex];
    final String currentUserName =
        currentStory.username ?? 'User ${currentStory.userId.substring(0, 4)}';

    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // Content
          PageView.builder(
            controller: _pageController,
            onPageChanged: (idx) {
              setState(() {
                _globalIndex = idx;
                _calculateIndices();
                _startTimer(); // default 5 seconds, adjusted if video
              });
            },
            itemCount: _allStories.length,
            itemBuilder: (context, index) {
              final story = _allStories[index];
              return Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: Colors.black,
                    child: story.type == 'video'
                        ? _VideoStoryPlayer(
                            url: story.url,
                            isActive: index == _globalIndex,
                            onInitialized: (duration) {
                              if (index == _globalIndex) {
                                _startTimer(duration: duration);
                              }
                            },
                            progressController: _progressController,
                          )
                        : CachedNetworkImage(
                            imageUrl: story.url,
                            fit: BoxFit.contain,
                            width: double.infinity,
                            height: double.infinity,
                            placeholder: (context, url) => const Center(
                                child: CircularProgressIndicator(
                                    color: Colors.white24)),
                          ),
                  ),
                  // Caption
                  if (story.caption != null && story.caption!.isNotEmpty)
                    Positioned(
                      bottom: 80,
                      left: 20,
                      right: 20,
                      child: Text(
                        story.caption!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          shadows: [
                            Shadow(
                                blurRadius: 4,
                                color: Colors.black87,
                                offset: Offset(1, 1))
                          ],
                        ),
                      ),
                    ),
                  // Song Indicator
                  if (story.audioUrl != null)
                    Positioned(
                      bottom: 180,
                      right: 20,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF0050).withValues(alpha: 0.8),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.music_note_rounded,
                            color: Colors.white, size: 20),
                      ),
                    ),
                ],
              );
            },
          ),

          // Navigation Taps
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: 100, // Leave some space for reply box
            child: GestureDetector(
              onTapUp: (details) {
                final width = MediaQuery.of(context).size.width;
                if (details.localPosition.dx < width * 0.3) {
                  // Previous
                  if (_globalIndex > 0) {
                    _pageController.previousPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut);
                  }
                } else {
                  // Next
                  if (_globalIndex < _allStories.length - 1) {
                    _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut);
                  } else {
                    Navigator.maybePop(context);
                  }
                }
              },
              behavior: HitTestBehavior.translucent,
              onLongPressStart: (_) => _pauseTimer(),
              onLongPressEnd: (_) => _resumeTimer(),
            ),
          ),

          // Top Gradient Overlay
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 140,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.6),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Glassmorphic Header
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 10,
            right: 10,
            child: Column(
              children: [
                // Progress Bar for CURRENT User
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: List.generate(_currentGroup.length, (index) {
                      return Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          height: 2.5,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: index < _currentStoryIndexInGroup
                              ? Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                )
                              : index == _currentStoryIndexInGroup
                                  ? AnimatedBuilder(
                                      animation: _progressController,
                                      builder: (context, child) {
                                        return FractionallySizedBox(
                                          alignment: Alignment.centerLeft,
                                          widthFactor:
                                              _progressController.value,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          ),
                                        );
                                      },
                                    )
                                  : null,
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 12),
                // User Info Overlay
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back,
                          color: Colors.white, size: 28),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (context) => UserProfileViewScreen(
                                  userId: currentStory.userId)),
                        );
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                          image: const DecorationImage(
                            image: AssetImage(
                                'assets/logo/logo.png'), // Fallback if no real image
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  currentUserName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    shadows: [
                                      Shadow(
                                          blurRadius: 4,
                                          color: Colors.black54,
                                          offset: Offset(0, 1))
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _getTimeSince(currentStory.createdAt),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontSize: 13,
                                  shadows: const [
                                    Shadow(
                                        blurRadius: 4,
                                        color: Colors.black54,
                                        offset: Offset(0, 1))
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (currentStory.audioUrl != null) ...[
                            const SizedBox(height: 2),
                            const Row(
                              children: [
                                Icon(Icons.bar_chart_rounded,
                                    color: Colors.white, size: 12),
                                SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Audio track playing...', // Add actual audio name if available
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded,
                                    color: Colors.white, size: 14),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_vert, color: Colors.white),
                      onPressed: () {
                        if (currentStory.userId == currentUserId) {
                          _deleteStory(currentStory.id);
                        } else {
                          // Show other options (e.g., report)
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Bottom Interaction Bar
          if (currentStory.userId != currentUserId)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).padding.bottom + 12,
                  top: 40,
                  left: 12,
                  right: 12,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 50,
                        decoration: BoxDecoration(
                          color: const Color(0xFF262626).withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.3),
                            width: 0.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _replyController,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 15),
                                cursorColor: Colors.white,
                                decoration: InputDecoration(
                                  hintText: 'Reply',
                                  hintStyle: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w400,
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 20, vertical: 0),
                                ),
                              ),
                            ),
                            if (_isTyping)
                              GestureDetector(
                                onTap: () async {
                                  if (currentUserId == null) return;
                                  final text = _replyController.text.trim();
                                  if (text.isEmpty) return;

                                  try {
                                    // Send message
                                    await ref
                                        .read(chatRepositoryProvider)
                                        .sendMessage(
                                          senderId: currentUserId,
                                          receiverId: currentStory.userId,
                                          text: text,
                                          replyText: currentStory.url,
                                        );

                                    // Create notification
                                    final currentUserProfile = ref
                                        .read(
                                            userProfileProvider(currentUserId))
                                        .value;
                                    final senderName =
                                        currentUserProfile?['username'] ??
                                            'Someone';

                                    await ref
                                        .read(socialRepositoryProvider)
                                        .createNotification(
                                          userId: currentStory.userId,
                                          actorId: currentUserId,
                                          type: 'story_reply',
                                          title: 'Story Reply',
                                          subtitle:
                                              '$senderName replied to your story: $text',
                                        );

                                    _replyController.clear();
                                    if (!context.mounted) return;
                                    FocusScope.of(context).unfocus();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                            content: Text('Reply sent!')));
                                  } catch (e) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                            content: Text(
                                                'Failed to send reply: $e')));
                                  }
                                },
                                child: const Padding(
                                  padding: EdgeInsets.only(right: 16),
                                  child: Text(
                                    'Send',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (!_isTyping) ...[
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () async {
                          if (currentUserId == null) return;
                          try {
                            await ref
                                .read(storyProvider.notifier)
                                .toggleLike(currentStory.id, currentUserId);

                            final currentUserProfile = ref
                                .read(userProfileProvider(currentUserId))
                                .value;
                            final senderName =
                                currentUserProfile?['username'] ?? 'Someone';

                            await ref
                                .read(socialRepositoryProvider)
                                .createNotification(
                                  userId: currentStory.userId,
                                  actorId: currentUserId,
                                  type: 'story_like',
                                  title: 'Story Reaction',
                                  subtitle:
                                      '$senderName reacted to your story ❤️',
                                );
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text('Failed to reaction: $e')));
                          }
                        },
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Icon(Icons.favorite_border_rounded,
                                  color: Colors.white, size: 32),
                              if (currentStory.likesCount > 0)
                                Positioned(
                                  bottom: 4,
                                  child: Text(
                                    '${currentStory.likesCount}',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        shadows: [
                                          Shadow(
                                              blurRadius: 2,
                                              color: Colors.black,
                                              offset: Offset(0, 1))
                                        ]),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VideoStoryPlayer extends StatefulWidget {
  final String url;
  final bool isActive;
  final Function(Duration duration)? onInitialized;
  final AnimationController? progressController;

  const _VideoStoryPlayer({
    required this.url,
    this.isActive = false,
    this.onInitialized,
    this.progressController,
  });

  @override
  State<_VideoStoryPlayer> createState() => _VideoStoryPlayerState();
}

class _VideoStoryPlayerState extends State<_VideoStoryPlayer> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() {
          _isInitialized = true;
          if (widget.isActive) _controller.play();
          if (widget.onInitialized != null) {
            widget.onInitialized!(_controller.value.duration);
          }
        });
      });

    widget.progressController?.addListener(_onProgressChanged);
  }

  @override
  void didUpdateWidget(_VideoStoryPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isInitialized) {
      if (widget.isActive && !oldWidget.isActive) {
        _controller.play();
      } else if (!widget.isActive && oldWidget.isActive) {
        _controller.pause();
        _controller.seekTo(Duration.zero);
      }
    }
  }

  void _onProgressChanged() {
    if (!mounted || !_isInitialized || !widget.isActive) return;
    if (widget.progressController?.isAnimating == false) {
      if (_controller.value.isPlaying) _controller.pause();
    } else {
      if (!_controller.value.isPlaying) _controller.play();
    }
  }

  @override
  void dispose() {
    widget.progressController?.removeListener(_onProgressChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white24),
      );
    }
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: _controller.value.size.width,
          height: _controller.value.size.height,
          child: VideoPlayer(_controller),
        ),
      ),
    );
  }
}

