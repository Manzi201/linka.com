import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../presentation/screens/call_screen.dart';
import '../presentation/screens/incoming_call_screen.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:uuid/uuid.dart';

/// A global service that listens for incoming WebRTC call invitations
/// via Supabase Realtime and shows the IncomingCallScreen overlay.
class CallService {
  static CallService? _instance;
  static CallService get instance => _instance ??= CallService._();

  CallService._();

  RealtimeChannel? _callChannel;
  final _supabase = Supabase.instance.client;
  bool _isListening = false;

  /// Start listening for incoming calls for the current user.
  /// Should be called once after the user logs in.
  void startListening(GlobalKey<NavigatorState> navigatorKey) {
    if (_isListening) return;

    final currentUserId = _supabase.auth.currentUser?.id;
    if (currentUserId == null) return;

    _callChannel = _supabase.channel('incoming_calls_$currentUserId');

    _callChannel!.onBroadcast(
      event: 'call_invite',
      callback: (payload) {
        debugPrint("Incoming call from ${payload['caller_name']}");

        final context = navigatorKey.currentContext;
        if (context == null) return;

        final String callerName = payload['caller_name'] ?? 'Unknown';
        final String? callerAvatar = payload['caller_avatar'];
        final bool isVideoCall = payload['is_video'] ?? false;
        final String channelName = payload['channel_name'] ?? '';
        final String callerId = payload['caller_id'] ?? '';
        final String uuid = const Uuid().v4();

        _showNativeIncomingCall(uuid, callerName, callerAvatar, isVideoCall,
            channelName, callerId, navigatorKey);

        // Show the incoming call screen (fallback or secondary overlay)
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'incoming_call'),
            builder: (_) => IncomingCallScreen(
              callerName: callerName,
              callerAvatar: callerAvatar,
              isVideoCall: isVideoCall,
              onAccept: () {
                // Pop the incoming call screen first
                if (navigatorKey.currentState?.canPop() ?? false) {
                  navigatorKey.currentState?.pop();
                }
                _acceptCall(uuid, channelName, isVideoCall, callerName,
                    callerAvatar, navigatorKey);
              },
              onDecline: () {
                // Pop the incoming call screen first
                if (navigatorKey.currentState?.canPop() ?? false) {
                  navigatorKey.currentState?.pop();
                }
                _declineCall(uuid, callerId, currentUserId, navigatorKey);
              },
            ),
          ),
        );
      },
    );

    // Listen to CallKit events
    FlutterCallkitIncoming.onEvent.listen((event) {
      if (event == null) return;

      switch (event.event) {
        case Event.actionCallAccept:
          final map = event.body as Map<String, dynamic>;
          // Delay to ensure navigator is fully mounted on cold starts
          Future.delayed(const Duration(milliseconds: 500), () {
            navigatorKey.currentState
                ?.popUntil((route) => route.settings.name != 'incoming_call');

            _acceptCall(
              map['id'],
              map['extra']['channelName'],
              map['type'] == 1,
              map['nameCaller'],
              map['avatar'],
              navigatorKey,
            );
          });
          break;
        case Event.actionCallDecline:
          final map = event.body as Map<String, dynamic>;
          Future.delayed(const Duration(milliseconds: 500), () {
            navigatorKey.currentState
                ?.popUntil((route) => route.settings.name != 'incoming_call');

            _declineCall(map['id'], map['extra']['callerId'], currentUserId,
                navigatorKey);
          });
          break;
        default:
          break;
      }
    });

    // Also listen for call declined events (when other user declines our call)
    _callChannel!.onBroadcast(
      event: 'call_declined',
      callback: (payload) {
        debugPrint("Call declined by ${payload['declined_by']}");
        // Pop CallScreen if we are the caller and it's currently showing
        navigatorKey.currentState
            ?.popUntil((route) => route.settings.name != 'call_screen');
      },
    );

    _callChannel!.subscribe();
    _isListening = true;
    debugPrint("CallService: Listening for incoming calls for $currentUserId");
  }

  Future<void> _showNativeIncomingCall(
      String uuid,
      String name,
      String? avatar,
      bool isVideo,
      String channelName,
      String callerId,
      GlobalKey<NavigatorState> navigatorKey) async {
    final params = CallKitParams(
      id: uuid,
      nameCaller: name,
      appName: 'Linka',
      avatar: avatar,
      handle: 'Linka Call',
      type: isVideo ? 1 : 0,
      duration: 30000,
      textAccept: 'Accept',
      textDecline: 'Decline',
      extra: <String, dynamic>{
        'channelName': channelName,
        'callerId': callerId
      },
      headers: <String, dynamic>{'apiKey': 'Abc@123!', 'platform': 'flutter'},
      android: const AndroidParams(
        isCustomNotification: true,
        isShowLogo: false,
        ringtonePath: 'system_ringtone_default',
        backgroundColor: '#09121F',
        backgroundUrl: 'https://i.pravatar.cc/500',
        actionColor: '#4CAF50',
      ),
      ios: const IOSParams(
        iconName: 'Linka',
        handleType: 'generic',
        supportsVideo: true,
        maximumCallGroups: 2,
        maximumCallsPerCallGroup: 1,
        audioSessionMode: 'default',
        audioSessionActive: true,
        audioSessionPreferredSampleRate: 44100.0,
        audioSessionPreferredIOBufferDuration: 0.005,
        supportsDTMF: true,
        supportsHolding: true,
        supportsGrouping: false,
        supportsUngrouping: false,
        ringtonePath: 'system_ringtone_default',
      ),
    );
    await FlutterCallkitIncoming.showCallkitIncoming(params);
  }

  void _acceptCall(String uuid, String channelName, bool isVideo, String name,
      String? avatar, GlobalKey<NavigatorState> navigatorKey) {
    FlutterCallkitIncoming.endAllCalls();

    // Check if we are already on a call screen to prevent double pushes
    bool isAlreadyOnCall = false;
    navigatorKey.currentState?.popUntil((route) {
      if (route.settings.name == 'call_screen') {
        isAlreadyOnCall = true;
      }
      return true; // Don't actually pop anything
    });

    if (isAlreadyOnCall) return;

    navigatorKey.currentState?.push(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'call_screen'),
        builder: (_) => CallScreen(
          channelName: channelName,
          isVideoCall: isVideo,
          callerName: name,
          callerAvatar: avatar,
          isCaller: false,
        ),
      ),
    );
  }

  void _declineCall(String uuid, String callerId, String currentUserId,
      GlobalKey<NavigatorState> navigatorKey) {
    FlutterCallkitIncoming.endAllCalls();
    _supabase.channel('incoming_calls_$callerId').sendBroadcastMessage(
      event: 'call_declined',
      payload: {'declined_by': currentUserId},
    );
    // Overlay popping is already handled by the caller or the event listener search
  }

  /// Send a call invitation to a specific user.
  /// Called from ChatScreen when the user taps the call button.
  Future<void> sendCallInvite({
    required String receiverUserId,
    required String channelName,
    required bool isVideoCall,
    required String callerName,
    String? callerAvatar,
  }) async {
    final callerId = _supabase.auth.currentUser?.id ?? '';

    final channel = _supabase.channel('incoming_calls_$receiverUserId');

    channel.subscribe((status, [error]) async {
      if (status == RealtimeSubscribeStatus.subscribed) {
        await channel.sendBroadcastMessage(
          event: 'call_invite',
          payload: {
            'caller_id': callerId,
            'caller_name': callerName,
            'caller_avatar': callerAvatar,
            'is_video': isVideoCall,
            'channel_name': channelName,
          },
        );
        // Unsubscribe after sending, the CallScreen's signaling channel handles the rest
        await Future.delayed(const Duration(seconds: 1));
        channel.unsubscribe();
      }
    });
  }

  /// Stop listening and clean up.
  void stopListening() {
    _callChannel?.unsubscribe();
    _callChannel = null;
    _isListening = false;
    debugPrint("CallService: Stopped listening for incoming calls");
  }
}

