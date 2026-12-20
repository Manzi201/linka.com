import 'dart:async';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'shared/widgets/linka_logo.dart';
import 'shared/widgets/auth_background.dart';
import 'core/localization/app_translations.dart';
import 'core/services/connectivity_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:upgrader/upgrader.dart';

// Mobile-only imports — use real package on native, stub on web
import 'core/stubs/onesignal_stub.dart'
    if (dart.library.io) 'package:onesignal_flutter/onesignal_flutter.dart';
import 'core/stubs/shorebird_stub.dart'
    if (dart.library.io) 'package:shorebird_code_push/shorebird_code_push.dart';

// Features
import 'features/social/presentation/screens/home_feed_screen.dart';
import 'features/chat/presentation/screens/conversations_list_screen.dart';
import 'features/marketplace/presentation/screens/marketplace_screen.dart';
import 'features/real_estate/presentation/screens/house_listings_screen.dart';
import 'features/auth/presentation/screens/login_screen.dart';
import 'features/auth/presentation/screens/profile_screen.dart';
import 'features/auth/presentation/screens/update_password_screen.dart';
import 'core/navigation/navigation_provider.dart';
import 'core/theme/theme_provider.dart';
import 'features/chat/data/chat_repository.dart';
import 'core/stubs/offline_queue_stub.dart'
    if (dart.library.io) 'features/chat/data/offline_message_queue.dart';
import 'core/stubs/call_service_stub.dart'
    if (dart.library.io) 'features/chat/data/call_service.dart';
import 'shared/widgets/promoted_ads_ticker.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase
  await Supabase.initialize(
    url: 'https://xspvldealkcmxxmsomil.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InhzcHZsZGVhbGtjbXh4bXNvbWlsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ5MzY4OTgsImV4cCI6MjA5MDUxMjg5OH0.SJO2QyY8AEsCRG2Lt1IRMB6F-TOcXLyOVI1pHs1N9ZM',
  );

  // Initialize OneSignal (mobile only)
  if (!kIsWeb) {
    OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
    OneSignal.initialize("461f946c-0538-4d3b-a0d4-326fea7b00de");
    OneSignal.Notifications.requestPermission(true);
  }

  // Initialize offline message queue (loads any unsent messages from disk)
  if (!kIsWeb) {
    await OfflineMessageQueue.instance.init();
  }

  runApp(
    const ProviderScope(
      child: LinkaApp(),
    ),
  );
}

class LinkaApp extends ConsumerStatefulWidget {
  const LinkaApp({super.key});

  @override
  ConsumerState<LinkaApp> createState() => _LinkaAppState();
}

class _LinkaAppState extends ConsumerState<LinkaApp>
    with WidgetsBindingObserver {
  late final StreamSubscription<AuthState> _authSubscription;
  StreamSubscription? _connectivitySubscription;
  final _shorebirdCodePush = kIsWeb ? null : ShorebirdUpdater();
  User? get currentUser => Supabase.instance.client.auth.currentUser;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkForUpdates();
    _authSubscription =
        Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (context) => const UpdatePasswordScreen()),
        );
      }
      if (data.event == AuthChangeEvent.signedIn) {
        CallService.instance.startListening(navigatorKey);
        ref.read(chatRepositoryProvider).trackPresence(data.session!.user.id);
      }
      if (data.event == AuthChangeEvent.signedOut) {
        CallService.instance.stopListening();
        final userId = Supabase.instance.client.auth.currentUser?.id;
        if (userId != null) {
          ref.read(chatRepositoryProvider).stopHeartbeat(userId);
        }
        ref.read(navigationProvider.notifier).state = 0;
      }
    });

    final user = currentUser;
    if (user != null) {
      CallService.instance.startListening(navigatorKey);
      ref.read(chatRepositoryProvider).trackPresence(user.id);

      // Flush queue if already online on startup
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final connectivity = ref.read(connectivityProvider).value;
        if (connectivity != null &&
            !connectivity.contains(ConnectivityResult.none)) {
          ref.read(chatRepositoryProvider).retryPendingMessages();
        }
      });
    }

    // Auto-retry queued messages when connectivity is restored
    ref.listen<AsyncValue<List<ConnectivityResult>>>(connectivityProvider,
        (previous, next) {
      final results = next.value;
      if (results != null) {
        final isOnline = !results.contains(ConnectivityResult.none);
        if (isOnline && OfflineMessageQueue.instance.pending.value.isNotEmpty) {
          ref.read(chatRepositoryProvider).retryPendingMessages();
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        ref.read(chatRepositoryProvider).startHeartbeat(userId);
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId != null) {
        ref.read(chatRepositoryProvider).stopHeartbeat(userId);
      }
    }
  }

  Future<void> _checkForUpdates() async {
    if (kIsWeb) return;
    try {
      final status = await _shorebirdCodePush!.checkForUpdate();
      if (status == UpdateStatus.outdated) {
        await _shorebirdCodePush!.update();
        debugPrint('Shorebird update downloaded and ready.');
      }
    } catch (e) {
      debugPrint('Shorebird update check failed: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription.cancel();
    _connectivitySubscription?.cancel();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      ref.read(chatRepositoryProvider).stopHeartbeat(userId);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentNav = ref.watch(navigationProvider);
    final themeMode = ref.watch(themeProvider);
    final accentColor = ref.watch(accentColorProvider);
    final fontFamily = ref.watch(fontFamilyProvider);
    final fontSize = ref.watch(fontSizeProvider);
    final currentLang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(currentLang, key);

    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Linka',
      theme: LinkaThemes.lightTheme(accentColor, fontFamily, fontSize),
      darkTheme: LinkaThemes.darkTheme(accentColor, fontFamily, fontSize),
      themeMode: themeMode,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ConnectivityOverlay(child: child!),
              ),
              if (!kIsWeb &&
                  (defaultTargetPlatform == TargetPlatform.android ||
                      defaultTargetPlatform == TargetPlatform.iOS))
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: PromotedAdsTicker(),
                ),
            ],
          ),
        );
      },
      home: UpgradeAlert(
        upgrader: Upgrader(
          durationUntilAlertAgain: const Duration(days: 1),
        ),
        dialogStyle: UpgradeDialogStyle.cupertino,
        showIgnore: false,
        showLater: true,
        barrierDismissible: false,
        child: StreamBuilder<AuthState>(
          stream: Supabase.instance.client.auth.onAuthStateChange,
          builder: (context, snapshot) {
            final session = Supabase.instance.client.auth.currentSession;
            if (session == null) {
              return const LoginScreen();
            }
            return Scaffold(
              body: IndexedStack(
                index: currentNav,
                children: const [
                  HomeFeedScreen(),
                  MarketplaceScreen(),
                  HouseListingsScreen(),
                  ConversationsListScreen(),
                  ProfileScreen(),
                ],
              ),
              bottomNavigationBar: NavigationBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                selectedIndex: currentNav,
                onDestinationSelected: (index) {
                  ref.read(navigationProvider.notifier).state = index;
                },
                destinations: [
                  NavigationDestination(
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home_rounded),
                    label: t('nav_home'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.shopping_bag_outlined),
                    selectedIcon: const Icon(Icons.shopping_bag_rounded),
                    label: t('nav_marketplace'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.maps_home_work_outlined),
                    selectedIcon: const Icon(Icons.maps_home_work_rounded),
                    label: t('nav_real_estate'),
                  ),
                  NavigationDestination(
                    icon: Consumer(
                      builder: (context, ref, _) {
                        final unreadAsync = ref.watch(
                            unreadMessagesCountProvider(
                                Supabase.instance.client.auth.currentUser?.id ??
                                    ''));
                        final count = unreadAsync.value ?? 0;
                        return Badge(
                          label: Text(count.toString()),
                          isLabelVisible: count > 0,
                          backgroundColor:
                              const Color(0xFFFF008A), // Linka Pink
                          child: const Icon(Icons.chat_bubble_outline_rounded),
                        );
                      },
                    ),
                    selectedIcon: Consumer(
                      builder: (context, ref, _) {
                        final unreadAsync = ref.watch(
                            unreadMessagesCountProvider(
                                Supabase.instance.client.auth.currentUser?.id ??
                                    ''));
                        final count = unreadAsync.value ?? 0;
                        return Badge(
                          label: Text(count.toString()),
                          isLabelVisible: count > 0,
                          backgroundColor: const Color(0xFFFF008A),
                          child: const Icon(Icons.chat_bubble_rounded),
                        );
                      },
                    ),
                    label: t('nav_chat'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.person_outline_rounded),
                    selectedIcon: const Icon(Icons.person_rounded),
                    label: t('nav_profile'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class ConnectivityOverlay extends ConsumerWidget {
  final Widget child;
  const ConnectivityOverlay({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(isOfflineProvider);
    final currentLang = ref.watch(languageProvider);
    String t(String key) => AppTranslations.translate(currentLang, key);

    return Stack(
      children: [
        child,
        if (isOffline)
          Positioned(
            top: MediaQuery.of(context).padding.top,
            left: 0,
            right: 0,
            child: Material(
              color: Colors.transparent,
              child: Container(
                color: Colors.redAccent.withOpacity(0.9),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.wifi_off_rounded,
                        color: Colors.white, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      t('offline_mode'),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class LinkaSplashScreen extends StatefulWidget {
  const LinkaSplashScreen({super.key});

  @override
  State<LinkaSplashScreen> createState() => _LinkaSplashScreenState();
}

class _LinkaSplashScreenState extends State<LinkaSplashScreen> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return const AuthBackground(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LinkaLogo(size: 48, showTagline: true),
            SizedBox(height: 32),
            CircularProgressIndicator(color: Color(0xFFFF008A)),
          ],
        ),
      ),
    );
  }
}
