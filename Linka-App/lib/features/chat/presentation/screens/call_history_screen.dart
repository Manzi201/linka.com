import 'package:flutter/material.dart';
import '../../../../core/widgets/linka_back_button.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:cached_network_image/cached_network_image.dart';

class CallHistoryScreen extends StatefulWidget {
  const CallHistoryScreen({super.key});

  @override
  State<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends State<CallHistoryScreen> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _callLogs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchCallLogs();
  }

  Future<void> _fetchCallLogs() async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) return;

      final response = await _supabase
          .from('call_logs')
          .select('''
            *,
            caller:caller_id(id, username, profile_image),
            receiver:receiver_id(id, username, profile_image)
          ''')
          .or('caller_id.eq.$currentUserId,receiver_id.eq.$currentUserId')
          .order('started_at', ascending: false)
          .limit(50);

      if (mounted) {
        setState(() {
          _callLogs = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching call logs: $e");
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteCallLog(String logId) async {
    final deletedLog = _callLogs.firstWhere((log) => log['id'] == logId);
    final logIndex = _callLogs.indexOf(deletedLog);

    // Optimistic delete - remove immediately so rebuilds don't crash
    setState(() {
      _callLogs.removeWhere((log) => log['id'] == logId);
    });
    try {
      await _supabase.from('call_logs').delete().eq('id', logId);
    } catch (e) {
      debugPrint('Error deleting log: $e');
      // If error occurs, revert local state and show snackbar
      if (mounted) {
        setState(() {
          _callLogs.insert(logIndex, deletedLog);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Failed to delete call log. Please try again.")),
        );
      }
    }
  }

  Future<void> _clearAllCallLogs() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All History?'),
        content: const Text('This will permanently delete ALL your call logs.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child:
                  const Text('Clear All', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed == true) {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) return;

      final previousLogs = List<Map<String, dynamic>>.from(_callLogs);
      setState(() {
        _callLogs.clear();
      });

      try {
        await _supabase
            .from('call_logs')
            .delete()
            .or('caller_id.eq.$currentUserId,receiver_id.eq.$currentUserId');
      } catch (e) {
        debugPrint('Error clearing history: $e');
        if (mounted) {
          setState(() {
            _callLogs = previousLogs;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Failed to clear call history.")),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Call History',
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        centerTitle: true,
        leading: const LinkaBackButton(),
        actions: [
          if (_callLogs.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_rounded,
                  color: Color(0xFF94A3B8)),
              onPressed: _clearAllCallLogs,
              tooltip: 'Clear All',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF007AFF)))
          : _callLogs.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  onRefresh: _fetchCallLogs,
                  color: const Color(0xFF007AFF),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    physics: const BouncingScrollPhysics(),
                    itemCount: _callLogs.length,
                    itemBuilder: (context, index) {
                      final log = _callLogs[index];
                      return Dismissible(
                        key: Key(log['id']),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          color: Colors.red,
                          child: const Icon(Icons.delete_outline,
                              color: Colors.white),
                        ),
                        confirmDismiss: (direction) async {
                          return await showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Delete Call Log?'),
                              content: const Text(
                                  'This will remove this record from your history.'),
                              actions: [
                                TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Cancel')),
                                TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('Delete',
                                        style: TextStyle(color: Colors.red))),
                              ],
                            ),
                          );
                        },
                        onDismissed: (direction) => _deleteCallLog(log['id']),
                        child: _buildCallLogTile(log),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF).withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.call_rounded,
                size: 48, color: Color(0xFF007AFF)),
          ),
          const SizedBox(height: 24),
          Text(
            'No Call History',
            style: TextStyle(
              color: theme.colorScheme.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Your recent calls will appear here',
            style: TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 13,
                fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildCallLogTile(Map<String, dynamic> callLog) {
    final currentUserId = _supabase.auth.currentUser?.id;
    final bool isCaller = callLog['caller_id'] == currentUserId;
    final otherUser = isCaller ? callLog['receiver'] : callLog['caller'];
    final String otherName = otherUser?['username'] ?? 'User';
    final String? otherAvatar = otherUser?['profile_image'];
    final String callType = callLog['call_type'] ?? 'audio';
    final String status = callLog['status'] ?? 'missed';
    final int duration = callLog['duration_seconds'] ?? 0;
    final DateTime startedAt = DateTime.parse(callLog['started_at']).toLocal();

    String durationText = '';
    if (duration > 0) {
      final minutes = duration ~/ 60;
      final seconds = duration % 60;
      durationText = minutes > 0 ? '${minutes}m ${seconds}s' : '${seconds}s';
    }

    IconData statusIcon;
    Color statusColor;
    String statusLabel;

    switch (status) {
      case 'answered':
        statusIcon =
            isCaller ? Icons.call_made_rounded : Icons.call_received_rounded;
        statusColor = const Color(0xFF10B981);
        statusLabel = durationText.isNotEmpty ? durationText : 'Answered';
        break;
      case 'declined':
        statusIcon = Icons.call_end_rounded;
        statusColor = const Color(0xFFEF4444);
        statusLabel = 'Declined';
        break;
      case 'missed':
      default:
        statusIcon =
            isCaller ? Icons.call_made_rounded : Icons.call_missed_rounded;
        statusColor = const Color(0xFFEF4444);
        statusLabel = isCaller ? 'No answer' : 'Missed';
        break;
    }

    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: theme.brightness == Brightness.dark
            ? const Color(0xFF1E293B)
            : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: status == 'missed' && !isCaller
                    ? const Color(0xFFEF4444).withValues(alpha: 0.2)
                    : const Color(0xFF007AFF).withValues(alpha: 0.2),
              ),
            ),
            child: CircleAvatar(
              radius: 26,
              backgroundColor: const Color(0xFFF1F5F9),
              backgroundImage: otherAvatar != null && otherAvatar.isNotEmpty
                  ? CachedNetworkImageProvider(otherAvatar)
                  : null,
              child: otherAvatar == null || otherAvatar.isEmpty
                  ? const Icon(Icons.person, color: Color(0xFF94A3B8), size: 26)
                  : null,
            ),
          ),
          title: Text(
            otherName,
            style: TextStyle(
              color: status == 'missed' && !isCaller
                  ? const Color(0xFFEF4444)
                  : theme.colorScheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Icon(statusIcon, size: 14, color: statusColor),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'â€¢ ${timeago.format(startedAt)}',
                    style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 11,
                        fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
          trailing: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF).withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              callType == 'video' ? Icons.videocam_rounded : Icons.call_rounded,
              color: const Color(0xFF007AFF),
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}

