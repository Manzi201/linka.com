import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../data/chat_repository.dart';
import '../../../../core/widgets/linka_back_button.dart';
import '../../../../core/localization/app_translations.dart';

class MemberSelectionScreen extends ConsumerStatefulWidget {
  final List<String> existingMemberIds;
  final String groupId;

  const MemberSelectionScreen({
    super.key,
    required this.existingMemberIds,
    required this.groupId,
  });

  @override
  ConsumerState<MemberSelectionScreen> createState() =>
      _MemberSelectionScreenState();
}

class _MemberSelectionScreenState extends ConsumerState<MemberSelectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _allMutuals = [];
  List<Map<String, dynamic>> _filteredMutuals = [];
  final Set<String> _selectedUserIds = {};
  bool _isLoading = true;
  bool _isInviting = false;

  @override
  void initState() {
    super.initState();
    _loadMutuals();
  }

  Future<void> _loadMutuals() async {
    final currentUserId = Supabase.instance.client.auth.currentUser!.id;
    final mutuals =
        await ref.read(chatRepositoryProvider).getMutualFollows(currentUserId);

    // Filter out users who are already in the group
    final filteredByMembership = mutuals
        .where((m) => !widget.existingMemberIds.contains(m['id']))
        .toList();

    if (mounted) {
      setState(() {
        _allMutuals = filteredByMembership;
        _filteredMutuals = filteredByMembership;
        _isLoading = false;
      });
    }
  }

  void _onSearch(String query) {
    setState(() {
      _filteredMutuals = _allMutuals.where((m) {
        final username = (m['username'] ?? '').toString().toLowerCase();
        return username.contains(query.toLowerCase());
      }).toList();
    });
  }

  Future<void> _inviteSelected() async {
    if (_selectedUserIds.isEmpty) return;
    setState(() => _isInviting = true);
    try {
      final repo = ref.read(chatRepositoryProvider);
      for (final userId in _selectedUserIds) {
        await repo.inviteToGroup(widget.groupId, userId);
      }
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
        setState(() => _isInviting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final lang = ref.watch(languageProvider);
    final primaryColor = theme.colorScheme.primary;

    String t(String key) => AppTranslations.translate(lang, key);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const LinkaBackButton(),
        title: Text(
          t('add_member'),
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 18,
            color: theme.colorScheme.onSurface,
          ),
        ),
        actions: [
          if (_selectedUserIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: _isInviting ? null : _inviteSelected,
                child: _isInviting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        t('invite'),
                        style: TextStyle(
                          color: primaryColor,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearch,
              decoration: InputDecoration(
                hintText: t('search'),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                filled: true,
                fillColor:
                    isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredMutuals.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_off_rounded,
                                size: 64,
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.2)),
                            const SizedBox(height: 16),
                            Text(
                              t('no_users_found'),
                              style: TextStyle(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.5),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: _filteredMutuals.length,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        itemBuilder: (context, index) {
                          final user = _filteredMutuals[index];
                          final userId = user['id'] as String;
                          final isSelected = _selectedUserIds.contains(userId);

                          return Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? primaryColor.withValues(alpha: 0.1)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ListTile(
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedUserIds.remove(userId);
                                  } else {
                                    _selectedUserIds.add(userId);
                                  }
                                });
                              },
                              leading: CircleAvatar(
                                radius: 24,
                                backgroundColor: isDark
                                    ? const Color(0xFF334155)
                                    : const Color(0xFFE2E8F0),
                                backgroundImage: user['profile_image'] != null
                                    ? CachedNetworkImageProvider(
                                        user['profile_image'])
                                    : null,
                                child: user['profile_image'] == null
                                    ? Icon(Icons.person_rounded,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.5))
                                    : null,
                              ),
                              title: Text(
                                user['username'] ?? 'User',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              trailing: Checkbox(
                                value: isSelected,
                                activeColor: primaryColor,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(4)),
                                onChanged: (val) {
                                  setState(() {
                                    if (val == true) {
                                      _selectedUserIds.add(userId);
                                    } else {
                                      _selectedUserIds.remove(userId);
                                    }
                                  });
                                },
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

