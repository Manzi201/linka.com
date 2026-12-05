import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'ad_promotion_widgets.dart';

class PromotedAdsTicker extends StatefulWidget {
  const PromotedAdsTicker({super.key});

  @override
  State<PromotedAdsTicker> createState() => _PromotedAdsTickerState();
}

class _PromotedAdsTickerState extends State<PromotedAdsTicker>
    with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _activeAds = [];
  bool _isVisible = false;
  int _currentAdIndex = 0;
  Timer? _visibilityTimer;
  Timer? _checkTimer;
  Timer? _progressTimer;
  Timer? _typingTimer;
  double _progressValue = 1.0;
  String _currentText = '';
  int _charIndex = 0;
  late AnimationController _animationController;
  late Animation<double> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _slideAnimation = Tween<double>(begin: -100, end: 0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutQuart),
    );
    _fetchAds();
    _startVisibilityCheck();
  }

  @override
  void dispose() {
    _visibilityTimer?.cancel();
    _checkTimer?.cancel();
    _progressTimer?.cancel();
    _typingTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _fetchAds() async {
    try {
      final res = await _supabase
          .from('ads')
          .select('*, profiles!user_id(username, profile_image)')
          .eq('is_active', true)
          .eq('status', 'active')
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _activeAds = List<Map<String, dynamic>>.from(res);
        });
      }
    } catch (e) {
      debugPrint('Ads Ticker fetch error: $e');
    }
  }

  void _startVisibilityCheck() {
    _checkTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      _checkAndShow();
    });
    _checkAndShow();
  }

  Future<void> _checkAndShow() async {
    if (_isVisible || _activeAds.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final lastShown = prefs.getInt('last_ad_ticker_show_time') ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;

    // 5 hours in milliseconds
    const fiveHours = 5 * 60 * 60 * 1000;

    if (now - lastShown >= fiveHours) {
      _showTicker();
      await prefs.setInt('last_ad_ticker_show_time', now);
    }
  }

  void _startProgress() {
    _progressValue = 1.0;
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!_isVisible || !mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _progressValue -=
            0.1 / 60; // 60 seconds total: 0.1s tick = 0.1/60th of progress
        if (_progressValue <= 0) {
          _progressValue = 0;
          timer.cancel();
        }
      });
    });
  }

  void _dismissTicker() {
    if (!mounted || !_isVisible) return;
    _visibilityTimer?.cancel();
    _progressTimer?.cancel();
    _animationController.reverse().then((_) {
      if (mounted) {
        setState(() {
          _isVisible = false;
        });
      }
    });
  }

  Future<void> _handleAdClick(Map<String, dynamic> ad) async {
    final targetUrl = ad['target_url'] as String?;
    if (targetUrl == null || targetUrl.isEmpty) return;

    try {
      final uri = Uri.parse(targetUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Ad redirect error: $e');
    }
  }

  void _showTicker() {
    if (!mounted) return;
    setState(() {
      _isVisible = true;
      _currentAdIndex = 0;
    });
    _animationController.forward();
    _startProgress();

    _visibilityTimer = Timer(const Duration(seconds: 60), () {
      _dismissTicker();
    });

    if (_activeAds.length > 1) {
      Timer.periodic(const Duration(seconds: 10), (timer) {
        if (!_isVisible || !mounted) {
          timer.cancel();
          return;
        }
        _nextAd();
      });
    }
    _startTyping();
  }

  void _nextAd() {
    setState(() {
      _currentAdIndex = (_currentAdIndex + 1) % _activeAds.length;
    });
    _startTyping();
  }

  void _startTyping() {
    _typingTimer?.cancel();
    final ad = _activeAds[_currentAdIndex];
    final fullText = ad['typing_text'] ?? ad['title'] ?? 'Promoted';
    _currentText = '';
    _charIndex = 0;

    _typingTimer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted || !_isVisible) {
        timer.cancel();
        return;
      }
      if (_charIndex < fullText.length) {
        setState(() {
          _currentText += fullText[_charIndex];
          _charIndex++;
        });
      } else {
        timer.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isVisible || _activeAds.isEmpty) return const SizedBox.shrink();

    final ad = _activeAds[_currentAdIndex];
    final mediaUrls = ad['media_urls'] as List<dynamic>? ?? [];
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _slideAnimation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _slideAnimation.value),
          child: Opacity(
            opacity: ((_slideAnimation.value + 100) / 100).clamp(0.0, 1.0),
            child: child,
          ),
        );
      },
      child: GestureDetector(
        onTap: () => _handleAdClick(ad),
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          height: 64,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [],
            border: Border.all(
              color: const Color(0xFFFF008A).withValues(alpha: 0.3),
              width: 1.5,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                Positioned(
                  right: -20,
                  bottom: -20,
                  child: Icon(
                    Icons.campaign_rounded,
                    size: 80,
                    color: const Color(0xFFFF008A).withValues(alpha: 0.05),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF008A).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: mediaUrls.isNotEmpty
                              ? AdMediaView(
                                  url: mediaUrls.first,
                                  isMuted:
                                      false, // Sounds should be heard for ads
                                  isVideo:
                                      ad['type']?.toString().toLowerCase() ==
                                          'video',
                                )
                              : Image.asset(
                                  'assets/logo/logo.png',
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => const Icon(
                                      Icons.stars_rounded,
                                      color: Color(0xFFFF008A)),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  (ad['profiles']?['username'] ?? 'Promoted')
                                      .toUpperCase(),
                                  style: const TextStyle(
                                    color: Color(0xFFFF008A),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF008A)
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'AD',
                                    style: TextStyle(
                                      color: Color(0xFFFF008A),
                                      fontSize: 8,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _currentText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: theme.colorScheme.onSurface,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16),
                        onPressed: _dismissTicker,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        style: IconButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurface
                              .withValues(alpha: 0.3),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: LinearProgressIndicator(
                    value: _progressValue,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Color(0xFFFF008A)),
                    backgroundColor: Colors.transparent,
                    minHeight: 3,
                  ),
                ),
              ],
            ), // end Stack
          ), // end ClipRRect
        ), // end Container
      ), // end GestureDetector
    ); // end AnimatedBuilder
  }
}
