import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/announcements_provider.dart';

class AnnouncementsTicker extends ConsumerStatefulWidget {
  const AnnouncementsTicker({super.key});

  @override
  ConsumerState<AnnouncementsTicker> createState() => _AnnouncementsTickerState();
}

class _AnnouncementsTickerState extends ConsumerState<AnnouncementsTicker> {
  late PageController _pageController;
  Timer? _timer;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startTimer(int count) {
    if (_timer?.isActive ?? false) {
      if (_currentPage >= count) {
        _currentPage = 0;
        if (_pageController.hasClients) _pageController.jumpToPage(0);
      }
      return; 
    }
    
    _timer?.cancel();
    if (count <= 1) return;
    
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (_pageController.hasClients) {
        _currentPage = (_currentPage + 1) % count;
        _pageController.animateToPage(
          _currentPage,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final announcementsAsync = ref.watch(announcementsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return announcementsAsync.when(
      data: (announcements) {
        if (announcements.isEmpty) return const SizedBox.shrink();

        // Start or restart timer when data changes
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _startTimer(announcements.length);
        });

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          height: 54, // Taller as requested
          width: double.infinity,
          decoration: BoxDecoration(
            color: isDark 
                ? theme.colorScheme.primary.withValues(alpha: 0.1)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.colorScheme.primary.withValues(alpha: 0.2),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.campaign_rounded,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  scrollDirection: Axis.vertical, // Upward scrolling
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: announcements.length,
                  itemBuilder: (context, index) {
                    final message = announcements[index]['message'] as String;
                    return Container(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.only(right: 16),
                      child: Text(
                        message,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSurface,
                          fontSize: 14,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}
