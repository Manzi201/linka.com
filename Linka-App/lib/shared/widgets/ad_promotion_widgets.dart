import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_volume_controller/flutter_volume_controller.dart';
import '../../features/dashboard/data/dashboard_repository.dart';
import '../../features/dashboard/presentation/screens/reward_claim_screen.dart';
import '../../core/navigation/navigation_provider.dart'
    show navigationProvider, routeObserver;

final activeAdVideoProvider = StateProvider<String?>((ref) => null);

class PromotedAdWidget extends StatefulWidget {
  final Map<String, dynamic> ad;
  final bool disableRotation;
  final bool isMuted;
  const PromotedAdWidget({
    super.key,
    required this.ad,
    this.disableRotation = false,
    this.isMuted = true,
  });

  @override
  State<PromotedAdWidget> createState() => _PromotedAdWidgetState();
}

class _PromotedAdWidgetState extends State<PromotedAdWidget> with RouteAware {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _allAds = [];
  int _currentIndex = 0;
  Timer? _rotationTimer;
  bool _isDismissed = false;
  bool _canDismiss = false;
  static const String _cooldownKey = 'ad_cooldowns';
  static const int _cooldownHours = 4;

  @override
  void initState() {
    super.initState();
    _allAds = [widget.ad];
    _currentIndex = 0; // Start with the provided ad
    if (!widget.disableRotation) {
      _fetchMoreAds();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is ModalRoute<void>) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    _rotationTimer?.cancel();
  }

  @override
  void didPopNext() {
    _startRotation();
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _rotationTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchMoreAds() async {
    try {
      final res = await _supabase
          .from('ads')
          .select('*, profiles!user_id(username, profile_image)')
          .eq('is_active', true)
          .eq('status', 'active')
          .order('created_at', ascending: false);

      if (mounted && res.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final Map<String, String> cooldowns = _getCooldowns(prefs);
        final now = DateTime.now();

        // Clean up old cooldowns
        cooldowns.removeWhere((id, timeStr) {
          final time = DateTime.tryParse(timeStr);
          return time == null || now.difference(time).inHours >= _cooldownHours;
        });
        await prefs.setString(_cooldownKey, _encodeCooldowns(cooldowns));

        setState(() {
          _allAds = List<Map<String, dynamic>>.from(res).where((ad) {
            return !cooldowns.containsKey(ad['id'].toString());
          }).toList();

          if (_allAds.isEmpty) {
            _allAds = [widget.ad];
          }
        });
      }
    } catch (e) {
      debugPrint('PromotedAdWidget fetch error: $e');
    }
  }

  Map<String, String> _getCooldowns(SharedPreferences prefs) {
    final str = prefs.getString(_cooldownKey);
    if (str == null) return {};
    try {
      final parts = str.split('|');
      final map = <String, String>{};
      for (final p in parts) {
        final pair = p.split(':');
        if (pair.length == 2) map[pair[0]] = pair[1];
      }
      return map;
    } catch (_) {
      return {};
    }
  }

  String _encodeCooldowns(Map<String, String> map) {
    return map.entries.map((e) => '${e.key}:${e.value}').join('|');
  }

  Future<void> _markAdCooldown(String adId) async {
    final prefs = await SharedPreferences.getInstance();
    final cooldowns = _getCooldowns(prefs);
    cooldowns[adId] = DateTime.now().toIso8601String();
    await prefs.setString(_cooldownKey, _encodeCooldowns(cooldowns));
  }

  void _startRotation() {
    _rotationTimer?.cancel();
    _rotationTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!mounted) return;

      final currentAd = _allAds[_currentIndex % _allAds.length];
      bool isVideo = currentAd['type']?.toString().toLowerCase() == 'video';

      if (isVideo) return;

      if (!widget.disableRotation) {
        _nextAd();
      }
    });
  }

  void _nextAd() {
    if (!mounted || _allAds.isEmpty) return;

    final completedAd = _allAds[_currentIndex % _allAds.length];
    _markAdCooldown(completedAd['id'].toString());

    setState(() {
      _currentIndex = (_currentIndex + 1) % _allAds.length;
      _canDismiss = false;
    });
    _startRotation();
  }

  @override
  Widget build(BuildContext context) {
    if (_isDismissed || _allAds.isEmpty) return const SizedBox.shrink();

    final currentAd = _allAds[_currentIndex % _allAds.length];
    final mediaUrls = currentAd['media_urls'] as List<dynamic>? ?? [];
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdPromotionScreen(ad: currentAd),
                  ),
                );
              },
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                      color: const Color(0xFFFF008A).withOpacity(0.3),
                      width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.15),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Hero(
                          tag: 'ad_${currentAd['id']}',
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              width: 90,
                              height: 90,
                              decoration: const BoxDecoration(
                                color: Colors.black,
                              ),
                              child: mediaUrls.isNotEmpty
                                  ? PageView.builder(
                                      itemCount: mediaUrls.length,
                                      itemBuilder: (context, mediaIndex) {
                                        final isVideo = currentAd['type']
                                                ?.toString()
                                                .toLowerCase() ==
                                            'video';
                                        return AdMediaView(
                                          key: ValueKey(
                                              'media_${currentAd['id']}_$mediaIndex'),
                                          url: mediaUrls[mediaIndex].toString(),
                                          isMuted: widget.isMuted,
                                          isVideo: isVideo,
                                          targetLoops: 1,
                                          onLoopsCompleted: (count) {
                                            if (count >= 1) {
                                              if (mounted) {
                                                setState(
                                                    () => _canDismiss = true);
                                              }
                                              if (!widget.disableRotation &&
                                                  isVideo) {
                                                _nextAd();
                                              }
                                            }
                                          },
                                        );
                                      },
                                    )
                                  : Image.asset(
                                      'assets/logo/logo.png',
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => const Icon(
                                          Icons.stars_rounded,
                                          color: Color(0xFFFF008A),
                                          size: 50),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFF008A)
                                          .withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'AD',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFFFF008A),
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      (currentAd['profiles']?['username'] ??
                                              'Promoted')
                                          .toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w900,
                                        color: isDark
                                            ? Colors.white38
                                            : Colors.black26,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                currentAd['title'] ?? 'Promotion',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : Colors.black,
                                  fontSize: 15,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    // Full text only for non-video ads
                    if ((currentAd['type']?.toString().toLowerCase() !=
                            'video') &&
                        (currentAd['typing_text'] ?? '')
                            .toString()
                            .isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withOpacity(0.06)
                              : Colors.black.withOpacity(0.04),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          currentAd['typing_text'].toString(),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white.withOpacity(0.85)
                                : Colors.black.withOpacity(0.75),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          currentAd['type']?.toString().toLowerCase() == 'video'
                              ? '🎬 Video Ad'
                              : '📢 Image Ad',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark ? Colors.white38 : Colors.black38,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    AdPromotionScreen(ad: currentAd),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF008A),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFF008A)
                                      .withOpacity(0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Open',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(Icons.arrow_forward_rounded,
                                    color: Colors.white, size: 13),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_canDismiss)
              Positioned(
                top: 4,
                right: -4,
                child: GestureDetector(
                  onTap: () {
                    setState(() => _isDismissed = true);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white24, width: 1.5),
                    ),
                    child: const Icon(Icons.close_rounded,
                        color: Colors.white, size: 16),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AdPromotionScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> ad;
  const AdPromotionScreen({super.key, required this.ad});

  @override
  ConsumerState<AdPromotionScreen> createState() => _AdPromotionScreenState();
}

class _AdPromotionScreenState extends ConsumerState<AdPromotionScreen> {
  bool _canClaim = false;
  bool _hasAlreadyClaimed = false;

  @override
  void initState() {
    super.initState();
    _checkInitialStatus();
  }

  Future<void> _checkInitialStatus() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    final hasClaimed = await ref
        .read(dashboardRepositoryProvider)
        .hasAlreadyClaimed(userId, widget.ad['id']);
    if (mounted) {
      setState(() => _hasAlreadyClaimed = hasClaimed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.ad;
    final mediaUrls = ad['media_urls'] as List<dynamic>? ?? [];
    final isVideo = ad['type']?.toString().toLowerCase() == 'video';

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (mediaUrls.isNotEmpty)
            AdMediaView(
              url: mediaUrls.first,
              isMuted: true,
              isVideo: isVideo,
              targetLoops: 100,
              onLoopsCompleted: (loops) {
                if (loops >= 1 && !_canClaim) {
                  setState(() => _canClaim = true);
                }
              },
            ),
          Positioned(
            top: 50,
            left: 20,
            child: CircleAvatar(
              backgroundColor: Colors.black45,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withOpacity(0.9),
                    Colors.transparent,
                  ],
                ),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'PROMOTED AD',
                          style: TextStyle(
                            color: Color(0xFFFF008A),
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                        if (isVideo)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _canClaim ? Colors.green : Colors.white10,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _canClaim ? 'COMPLETED' : 'WATCHING...',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ad['title'] ?? '',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      ad['typing_text'] ?? '',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 40),
                    Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _hasAlreadyClaimed
                                ? null
                                : () {
                                    if (!_canClaim && isVideo) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                            content: Text(
                                                'Please watch the ad to the end first.')),
                                      );
                                      return;
                                    }
                                    // Navigate to claim screen
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => RewardClaimScreen(
                                            ad: ad, verifiedByWatch: _canClaim),
                                      ),
                                    );
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _hasAlreadyClaimed
                                  ? Colors.grey
                                  : Colors.amber,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Text(
                              _hasAlreadyClaimed
                                  ? 'REWARD ALREADY CLAIMED'
                                  : isVideo
                                      ? 'CLAIM REWARD (0.01%)'
                                      : 'CLAIM REWARD',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () {},
                          child: Text(
                            'Learn More About Ads',
                            style: TextStyle(
                                color: Colors.white.withOpacity(0.6)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AdMediaView extends ConsumerStatefulWidget {
  final String url;
  final bool isMuted;
  final bool? isVideo;
  final Function(int)? onLoopsCompleted;
  final int targetLoops;
  const AdMediaView({
    super.key,
    required this.url,
    this.isMuted = true,
    this.isVideo,
    this.onLoopsCompleted,
    this.targetLoops = 1,
  });

  @override
  ConsumerState<AdMediaView> createState() => _AdMediaViewState();
}

class _AdMediaViewState extends ConsumerState<AdMediaView>
    with WidgetsBindingObserver, RouteAware {
  VideoPlayerController? _controller;
  bool _isVideo = false;
  bool _isError = false;
  int _loopCount = 0;
  bool _durationReached = false;
  bool _isVisible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
    _initMedia();
    _listenToVolume();
  }

  void _listenToVolume() {
    // Only unmute via phone hardware buttons.
    FlutterVolumeController.addListener((volume) {
      if (mounted && _controller != null && _isVisible) {
        if (_controller!.value.volume == 0) {
          _controller?.setVolume(1.0);
          setState(() {});
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is ModalRoute<void>) {
      routeObserver.subscribe(this, route);
    }
    _checkRouteVisibility();
  }

  @override
  void didPushNext() {
    if (_isVideo && _controller != null) {
      _controller?.pause();
    }
  }

  @override
  void didPopNext() {
    _checkRouteVisibility();
  }

  void _checkRouteVisibility() {
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (!isCurrent && _isVideo && _controller != null) {
      _controller?.pause();
      if (ref.read(activeAdVideoProvider) == widget.url) {
        ref.read(activeAdVideoProvider.notifier).state = null;
      }
    } else if (isCurrent && _isVideo && _isVisible && _controller != null) {
      if (_loopCount < widget.targetLoops) {
        final activeVideo = ref.read(activeAdVideoProvider);
        if (activeVideo == null || activeVideo == widget.url) {
          _controller?.play();
          ref.read(activeAdVideoProvider.notifier).state = widget.url;
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (!_isVideo || _controller == null || !_controller!.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _controller?.pause();
      if (ref.read(activeAdVideoProvider) == widget.url) {
        ref.read(activeAdVideoProvider.notifier).state = null;
      }
    } else if (state == AppLifecycleState.resumed && _isVisible) {
      if (_loopCount < widget.targetLoops) {
        final activeVideo = ref.read(activeAdVideoProvider);
        if (activeVideo == null || activeVideo == widget.url) {
          _controller?.play();
          ref.read(activeAdVideoProvider.notifier).state = widget.url;
        }
      }
    }
  }

  @override
  void didUpdateWidget(AdMediaView oldWidget) {
    if (oldWidget.url != widget.url) {
      _controller?.removeListener(_videoListener);
      _controller?.dispose();
      _initMedia();
    }
    super.didUpdateWidget(oldWidget);
  }

  void _initMedia() {
    if (widget.isVideo != null) {
      _isVideo = widget.isVideo!;
    } else {
      final parts = widget.url.split('?').first.split('.');
      final ext = parts.isNotEmpty ? parts.last.toLowerCase() : '';
      _isVideo =
          ['mp4', 'mov', '3gp', 'avi', 'm4v', 'mkv', 'webm'].contains(ext);
    }

    if (_isVideo) {
      _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
        ..initialize().then((_) {
          if (mounted) {
            setState(() {});
            _controller?.setLooping(true);
            // Always start muted; ONLY unmuted via hardware button _volumeSub
            _controller?.setVolume(0.0);
            _controller?.addListener(_videoListener);
            if (_isVisible) {
              final activeVideo = ref.read(activeAdVideoProvider);
              if (activeVideo == null) {
                _controller?.play();
                ref.read(activeAdVideoProvider.notifier).state = widget.url;
              }
            }
            if (widget.onLoopsCompleted != null) {
              widget.onLoopsCompleted!(0);
            }
          }
        }).catchError((e) {
          if (mounted) setState(() => _isError = true);
        });
    }
  }

  void _videoListener() {
    if (_controller == null || !_controller!.value.isInitialized) return;
    final pos = _controller!.value.position;
    final dur = _controller!.value.duration;

    if (pos >= dur - const Duration(milliseconds: 30)) {
      if (!_durationReached) {
        _durationReached = true;
        _loopCount++;
        if (widget.onLoopsCompleted != null) {
          widget.onLoopsCompleted!(_loopCount);
        }
        if (_loopCount >= widget.targetLoops) {
          _controller?.pause();
          _controller?.seekTo(dur);
          _controller?.setLooping(false);
          if (ref.read(activeAdVideoProvider) == widget.url) {
            ref.read(activeAdVideoProvider.notifier).state = null;
          }
        }
      }
    } else {
      _durationReached = false;
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    FlutterVolumeController.removeListener();
    _controller?.removeListener(_videoListener);
    _controller?.dispose();
    if (ref.read(activeAdVideoProvider) == widget.url) {
      Future.microtask(() {
        if (mounted) ref.read(activeAdVideoProvider.notifier).state = null;
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Tab awareness for RootNavigation
    final activeTab = ref.watch(navigationProvider);
    if (activeTab != 0 && ModalRoute.of(context)?.settings.name == '/') {
      _controller?.pause();
    }

    if (_isError) {
      return const Center(
          child: Icon(Icons.error_outline, color: Colors.white24));
    }

    if (_isVideo) {
      if (_controller == null || !_controller!.value.isInitialized) {
        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
      }
      return VisibilityDetector(
        key: Key('ad_${widget.url}'),
        onVisibilityChanged: (info) {
          if (!mounted) return;
          final visible = info.visibleFraction > 0.5;
          if (visible != _isVisible) {
            setState(() => _isVisible = visible);
            if (visible) {
              if (_loopCount < widget.targetLoops) {
                final activeVideo = ref.read(activeAdVideoProvider);
                if (activeVideo == null || activeVideo == widget.url) {
                  _controller?.play();
                  ref.read(activeAdVideoProvider.notifier).state = widget.url;
                }
              }
            } else {
              _controller?.pause();
              if (ref.read(activeAdVideoProvider) == widget.url) {
                ref.read(activeAdVideoProvider.notifier).state = null;
              }
            }
          }
        },
        child: Consumer(
          builder: (context, ref, child) {
            final activeVideo = ref.watch(activeAdVideoProvider);
            if (activeVideo != null &&
                activeVideo != widget.url &&
                _controller?.value.isPlaying == true) {
              Future.microtask(() => _controller?.pause());
            } else if (activeVideo == null &&
                _isVisible &&
                _loopCount < widget.targetLoops &&
                _controller?.value.isPlaying == false) {
              Future.microtask(() {
                if (mounted &&
                    _isVisible &&
                    ref.read(activeAdVideoProvider) == null) {
                  _controller?.play();
                  ref.read(activeAdVideoProvider.notifier).state = widget.url;
                }
              });
            }
            return child!;
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _controller!.value.size.width,
                    height: _controller!.value.size.height,
                    child: VideoPlayer(_controller!),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return CachedNetworkImage(
      imageUrl: widget.url,
      fit: BoxFit.cover,
      placeholder: (context, url) => const Center(
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      errorWidget: (context, url, error) => const Center(
        child: Icon(Icons.image_not_supported, color: Colors.white24),
      ),
    );
  }
}
