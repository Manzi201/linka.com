import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/widgets/linka_back_button.dart';
import '../../data/call_service.dart';

class CallScreen extends StatefulWidget {
  final String channelName;
  final bool isVideoCall;
  final String callerName;
  final String? callerAvatar;
  final bool isCaller;
  final String? receiverUserId; // Needed for call log

  const CallScreen({
    super.key,
    required this.channelName,
    required this.isVideoCall,
    required this.callerName,
    this.callerAvatar,
    required this.isCaller,
    this.receiverUserId,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();

  MediaStream? _localStream;
  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, RTCVideoRenderer> _remoteRenderers = {};
  final Map<String, String> _remoteNames = {};
  late RealtimeChannel _signalingChannel;

  bool _muted = false;
  bool _cameraTurnedOff = false;
  bool _localUserJoined = false;
  bool _isEnding = false;

  Timer? _callTimer;
  int _callDurationSeconds = 0;
  String? _callLogId;

  final Map<String, dynamic> _configuration = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
    ]
  };

  @override
  void initState() {
    super.initState();
    _initRenderer();
    _initWebRTC();
    if (widget.isCaller) {
      _createCallLog();
    }
  }

  String get _formattedDuration {
    final minutes = (_callDurationSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_callDurationSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _startCallTimer() {
    _callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _callDurationSeconds++;
        });
      }
    });
  }

  Future<void> _createCallLog() async {
    try {
      final currentUserId = Supabase.instance.client.auth.currentUser?.id;
      if (currentUserId == null || widget.receiverUserId == null) return;

      final response = await Supabase.instance.client
          .from('call_logs')
          .insert({
            'caller_id': currentUserId,
            'receiver_id': widget.receiverUserId,
            'call_type': widget.isVideoCall ? 'video' : 'audio',
            'status': 'missed',
            'started_at': DateTime.now().toUtc().toIso8601String(),
          })
          .select('id')
          .single();

      _callLogId = response['id'];
      debugPrint("Call log created: $_callLogId");
    } catch (e) {
      debugPrint("Error creating call log: $e");
    }
  }

  Future<void> _updateCallLog({required String status, int? duration}) async {
    if (_callLogId == null) return;
    try {
      final updateData = <String, dynamic>{'status': status};
      if (duration != null) {
        updateData['duration_seconds'] = duration;
        updateData['ended_at'] = DateTime.now().toUtc().toIso8601String();
      }
      await Supabase.instance.client
          .from('call_logs')
          .update(updateData)
          .eq('id', _callLogId!);
    } catch (e) {
      debugPrint("Error updating call log: $e");
    }
  }

  Future<void> _initRenderer() async {
    await _localRenderer.initialize();
  }

  Future<void> _initWebRTC() async {
    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': widget.isVideoCall ? {'facingMode': 'user'} : false,
      });

      _localRenderer.srcObject = _localStream;
      if (mounted) setState(() => _localUserJoined = true);

      _signalingChannel =
          Supabase.instance.client.channel('call_${widget.channelName}');

      _signalingChannel.onBroadcast(
          event: 'join',
          callback: (payload) async {
            final remoteUserId = payload['userId'];
            if (remoteUserId == Supabase.instance.client.auth.currentUser?.id) {
              return;
            }

            debugPrint("User $remoteUserId joined, initiating connection...");
            await _createPeerConnection(remoteUserId);

            var offer = await _peerConnections[remoteUserId]?.createOffer();
            await _peerConnections[remoteUserId]?.setLocalDescription(offer!);
            await _signalingChannel.sendBroadcastMessage(
              event: 'offer',
              payload: {
                'sdp': offer?.sdp,
                'targetId': remoteUserId,
                'senderId': Supabase.instance.client.auth.currentUser?.id,
                'senderName': Supabase.instance.client.auth.currentUser
                        ?.userMetadata?['username'] ??
                    'User',
              },
            );
          });

      _signalingChannel.onBroadcast(
          event: 'offer',
          callback: (payload) async {
            final targetId = payload['targetId'];
            final senderId = payload['senderId'];
            if (targetId != Supabase.instance.client.auth.currentUser?.id) {
              return;
            }

            debugPrint("Got offer from $senderId");
            await _createPeerConnection(senderId);

            var offer = RTCSessionDescription(payload['sdp'], 'offer');
            await _peerConnections[senderId]?.setRemoteDescription(offer);

            var answer = await _peerConnections[senderId]?.createAnswer();
            await _peerConnections[senderId]?.setLocalDescription(answer!);

            await _signalingChannel.sendBroadcastMessage(
              event: 'answer',
              payload: {
                'sdp': answer?.sdp,
                'targetId': senderId,
                'senderId': Supabase.instance.client.auth.currentUser?.id,
              },
            );

            if (mounted) {
              setState(() {
                _remoteNames[senderId] = payload['senderName'] ?? 'Remote User';
              });
            }
          });

      _signalingChannel.onBroadcast(
          event: 'answer',
          callback: (payload) async {
            final targetId = payload['targetId'];
            final senderId = payload['senderId'];
            if (targetId != Supabase.instance.client.auth.currentUser?.id) {
              return;
            }

            var answer = RTCSessionDescription(payload['sdp'], 'answer');
            await _peerConnections[senderId]?.setRemoteDescription(answer);
          });

      _signalingChannel.onBroadcast(
          event: 'candidate',
          callback: (payload) async {
            final targetId = payload['targetId'];
            final senderId = payload['senderId'];
            if (targetId != Supabase.instance.client.auth.currentUser?.id) {
              return;
            }

            var candidate = RTCIceCandidate(
              payload['candidate'],
              payload['sdpMid'],
              payload['sdpMLineIndex'],
            );
            await _peerConnections[senderId]?.addCandidate(candidate);
          });

      _signalingChannel.onBroadcast(
          event: 'call_end',
          callback: (payload) {
            final endedBy = payload['ended_by'];
            final currentUserId = Supabase.instance.client.auth.currentUser?.id;

            // Ignore if we ended it ourselves
            if (endedBy != null && endedBy == currentUserId) return;

            if (endedBy != null && _peerConnections.containsKey(endedBy)) {
              _removeParticipant(endedBy);
              if (_peerConnections.isEmpty) _endCall(sendEvent: false);
            } else if (endedBy == null) {
              // If ended_by is null, it's ambiguous, only end if we are in a 1-on-1 and not caller
              // or if we haven't connected yet (initial signaling failure)
              _endCall(sendEvent: false);
            }
          });

      _signalingChannel.subscribe((status, [error]) async {
        if (status == RealtimeSubscribeStatus.subscribed) {
          debugPrint("Subscribed to signaling channel");
          await _signalingChannel.sendBroadcastMessage(
            event: 'join',
            payload: {'userId': Supabase.instance.client.auth.currentUser?.id},
          );
        }
      });
    } catch (e) {
      debugPrint("WebRTC Init Error: $e");
    }
  }

  Future<void> _createPeerConnection(String remoteUserId) async {
    if (_peerConnections.containsKey(remoteUserId)) return;

    final pc = await createPeerConnection(_configuration);
    _peerConnections[remoteUserId] = pc;

    _localStream?.getTracks().forEach((track) {
      pc.addTrack(track, _localStream!);
    });

    pc.onIceCandidate = (RTCIceCandidate candidate) async {
      await _signalingChannel.sendBroadcastMessage(
        event: 'candidate',
        payload: {
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
          'targetId': remoteUserId,
          'senderId': Supabase.instance.client.auth.currentUser?.id,
        },
      );
    };

    pc.onAddStream = (MediaStream stream) async {
      final renderer = RTCVideoRenderer();
      await renderer.initialize();
      renderer.srcObject = stream;
      if (mounted) {
        setState(() {
          _remoteRenderers[remoteUserId] = renderer;
          if (_callTimer == null) _startCallTimer();
        });
      }
    };

    pc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        _removeParticipant(remoteUserId);
      }
    };
  }

  void _removeParticipant(String userId) {
    if (mounted) {
      setState(() {
        _peerConnections[userId]?.close();
        _peerConnections.remove(userId);
        _remoteRenderers[userId]?.dispose();
        _remoteRenderers.remove(userId);
        _remoteNames.remove(userId);
      });
    }
  }

  @override
  void dispose() {
    _callTimer?.cancel();
    _signalingChannel.unsubscribe();
    _localStream?.dispose();
    for (var pc in _peerConnections.values) {
      pc.close();
      pc.dispose();
    }
    for (var r in _remoteRenderers.values) {
      r.dispose();
    }
    _localRenderer.dispose();
    super.dispose();
  }

  void _endCall({bool sendEvent = true}) async {
    if (_isEnding) return;
    _isEnding = true;

    if (_callDurationSeconds > 0) {
      await _updateCallLog(status: 'answered', duration: _callDurationSeconds);
    }
    if (sendEvent) {
      try {
        await _signalingChannel.sendBroadcastMessage(
          event: 'call_end',
          payload: {'ended_by': Supabase.instance.client.auth.currentUser?.id},
        );
      } catch (_) {}
    }
    _callTimer?.cancel();
    if (mounted) {
      Navigator.pop(context);
    }
  }

  void _onToggleMute() {
    if (_localStream != null) {
      bool enabled = _localStream!.getAudioTracks()[0].enabled;
      _localStream!.getAudioTracks()[0].enabled = !enabled;
      setState(() => _muted = !_muted);
    }
  }

  void _onSwitchCamera() async {
    if (_localStream != null && widget.isVideoCall) {
      final videoTrack = _localStream!.getVideoTracks().firstOrNull;
      if (videoTrack != null) await Helper.switchCamera(videoTrack);
    }
  }

  void _onToggleCamera() {
    if (_localStream != null && widget.isVideoCall) {
      bool enabled = _localStream!.getVideoTracks()[0].enabled;
      _localStream!.getVideoTracks()[0].enabled = !enabled;
      setState(() => _cameraTurnedOff = !_cameraTurnedOff);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _endCall();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Background / Video Grid
            if (widget.isVideoCall)
              _buildVideoGrid()
            else
              _buildAudioCallBackground(),

            // Top Header
            SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.3),
                        shape: BoxShape.circle,
                      ),
                      child: LinkaBackButton(
                        color: Colors.white,
                        onPressed: () => _endCall(),
                      ),
                    ),
                    if (_remoteRenderers.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1)),
                        ),
                        child: Text(
                          _formattedDuration,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5),
                        ),
                      ),
                    const SizedBox(width: 40), // Balance
                  ],
                ),
              ),
            ),

            // Local Video (floating)
            if (widget.isVideoCall &&
                _localUserJoined &&
                !_cameraTurnedOff &&
                _remoteRenderers.isNotEmpty)
              Positioned(
                top: 100,
                right: 20,
                child: Container(
                  width: 110,
                  height: 160,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2), width: 2),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 15,
                          offset: const Offset(0, 5)),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: RTCVideoView(_localRenderer,
                        mirror: true,
                        objectFit:
                            RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
                  ),
                ),
              ),

            // Toolbar
            Positioned(
              bottom: 40,
              left: 20,
              right: 20,
              child: _buildGlassToolbar(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAudioCallBackground() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF0F172A),
            const Color(0xFF1E293B).withValues(alpha: 0.9),
            const Color(0xFF0F172A),
          ],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              // Ripple animation would be nice here, for now a glow
              Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05),
                ),
              ),
              CircleAvatar(
                radius: 70,
                backgroundImage: widget.callerAvatar != null
                    ? NetworkImage(widget.callerAvatar!)
                    : null,
                child: widget.callerAvatar == null
                    ? const Icon(Icons.person, size: 70, color: Colors.white24)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 32),
          Text(widget.callerName,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5)),
          const SizedBox(height: 12),
          Text(
            _remoteRenderers.isNotEmpty
                ? 'Ongoing Call'
                : (widget.isCaller ? 'Calling...' : 'Ringing...'),
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 16,
                fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildToolBtn(
              icon: _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
              color: _muted
                  ? Colors.red.withValues(alpha: 0.8)
                  : Colors.white.withValues(alpha: 0.1),
              iconColor: Colors.white,
              onTap: _onToggleMute,
            ),
            SizedBox(
                width: widget.isVideoCall
                    ? 12
                    : 100), // Larger space for audio call as requested
            if (widget.isVideoCall) ...[
              _buildToolBtn(
                icon: _cameraTurnedOff
                    ? Icons.videocam_off_rounded
                    : Icons.videocam_rounded,
                color: _cameraTurnedOff
                    ? Colors.red.withValues(alpha: 0.8)
                    : Colors.white.withValues(alpha: 0.1),
                iconColor: Colors.white,
                onTap: _onToggleCamera,
              ),
              const SizedBox(width: 12),
              _buildToolBtn(
                icon: Icons.switch_camera_rounded,
                color: Colors.white.withValues(alpha: 0.1),
                iconColor: Colors.white,
                onTap: _onSwitchCamera,
              ),
              const SizedBox(width: 12),
              _buildToolBtn(
                icon: Icons.person_add_rounded,
                color: Colors.white.withValues(alpha: 0.1),
                iconColor: Colors.white,
                onTap: _onAddParticipant,
              ),
              const SizedBox(width: 12),
            ],
            _buildToolBtn(
              icon: Icons.call_end_rounded,
              color: Colors.red,
              iconColor: Colors.white,
              onTap: () => _endCall(),
              size: 64,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolBtn(
      {required IconData icon,
      required Color color,
      required Color iconColor,
      required VoidCallback onTap,
      double size = 52}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: size * 0.45),
      ),
    );
  }

  Widget _buildVideoGrid() {
    final participants = _remoteRenderers.entries.toList();
    if (participants.isEmpty) {
      // Show local video full-screen until someone joins
      if (_localUserJoined && !_cameraTurnedOff) {
        return RTCVideoView(_localRenderer,
            mirror: true,
            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover);
      }
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 50,
              backgroundImage: widget.callerAvatar != null
                  ? NetworkImage(widget.callerAvatar!)
                  : null,
              child: widget.callerAvatar == null
                  ? const Icon(Icons.person, size: 50, color: Colors.white)
                  : null,
            ),
            const SizedBox(height: 16),
            const Text('Waiting for user to join...',
                style: TextStyle(color: Colors.white, fontSize: 16)),
          ],
        ),
      );
    }

    if (participants.length == 1) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: RTCVideoView(participants[0].value,
            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
      );
    }

    return GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: participants.length > 2 ? 2 : 1,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: participants.length,
      itemBuilder: (context, index) {
        final userId = participants[index].key;
        final renderer = participants[index].value;
        return Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: RTCVideoView(renderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
            ),
            Positioned(
              bottom: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(4)),
                child: Text(_remoteNames[userId] ?? 'User',
                    style: const TextStyle(color: Colors.white, fontSize: 10)),
              ),
            ),
          ],
        );
      },
    );
  }

  void _onAddParticipant() async {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    if (currentUserId == null) return;

    final result = await showModalBottomSheet<String>(
      context: context,
      
      builder: (context) => Container(
        decoration: const BoxDecoration(
            color: Color(0xFF09121F),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(
          children: [
            const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('Invite Participant',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold))),
            Expanded(
              child: StreamBuilder(
                stream: Supabase.instance.client.from('follows').stream(
                    primaryKey: ['id']).eq('follower_id', currentUserId),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final follows = snapshot.data as List;
                  return ListView.builder(
                    itemCount: follows.length,
                    itemBuilder: (context, index) {
                      final followingId = follows[index]['following_id'];
                      return FutureBuilder(
                        future: Supabase.instance.client
                            .from('profiles')
                            .select()
                            .eq('id', followingId)
                            .single(),
                        builder: (context, profileSnap) {
                          if (!profileSnap.hasData) return const SizedBox();
                          final profile =
                              profileSnap.data as Map<String, dynamic>;
                          return ListTile(
                            leading: CircleAvatar(
                                backgroundImage:
                                    profile['profile_image'] != null
                                        ? NetworkImage(profile['profile_image'])
                                        : null),
                            title: Text(profile['username'] ?? 'User',
                                style: const TextStyle(color: Colors.white)),
                            onTap: () => Navigator.pop(context, followingId),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      debugPrint("Inviting $result to call...");
      await CallService.instance.sendCallInvite(
        receiverUserId: result,
        channelName: widget.channelName,
        isVideoCall: widget.isVideoCall,
        callerName: Supabase
                .instance.client.auth.currentUser?.userMetadata?['username'] ??
            'User',
        callerAvatar: Supabase
            .instance.client.auth.currentUser?.userMetadata?['profile_image'],
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Invitation sent')));
      }
    }
  }
}

