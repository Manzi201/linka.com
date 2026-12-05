import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../data/chat_repository.dart';
import 'group_chat_screen.dart';
import 'package:linka_app/shared/widgets/linka_background.dart';
import '../../../../core/theme/theme_provider.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen>
    with SingleTickerProviderStateMixin {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _phoneController = TextEditingController();
  final _supabase = Supabase.instance.client;

  File? _groupImage;
  bool _isCreating = false;
  Map<String, dynamic>? _foundUser;
  final List<Map<String, dynamic>> _selectedUsers = [];

  late AnimationController _avatarPulse;

  @override
  void initState() {
    super.initState();
    _avatarPulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _phoneController.dispose();
    _avatarPulse.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _groupImage = File(picked.path));
    }
  }

  Future<void> _searchUser(String phone) async {
    if (phone.length < 8) {
      if (_foundUser != null) setState(() => _foundUser = null);
      return;
    }
    try {
      final user = await _supabase
          .from('profiles')
          .select()
          .eq('phone', phone)
          .maybeSingle();
      if (mounted) setState(() => _foundUser = user);
    } catch (_) {}
  }

  Future<void> _createGroup() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a group name')));
      return;
    }
    setState(() => _isCreating = true);
    try {
      final userId = _supabase.auth.currentUser!.id;
      String? imageUrl;

      if (_groupImage != null) {
        final fileName = '${const Uuid().v4()}_group.jpg';
        final path = 'groups/$fileName';
        await _supabase.storage.from('chat-files').upload(path, _groupImage!);
        imageUrl = _supabase.storage.from('chat-files').getPublicUrl(path);
      }

      final group = await ref.read(chatRepositoryProvider).createGroup(
            creatorId: userId,
            name: name,
            description: _descController.text.trim(),
            groupImage: imageUrl,
          );

      for (final user in _selectedUsers) {
        await ref
            .read(chatRepositoryProvider)
            .inviteToGroup(group['id'], user['id']);
      }

      if (mounted) {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => GroupChatScreen(
              groupId: group['id'],
              groupName: group['name'],
              groupImage: group['group_image'],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to create group: $e')));
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = ref.watch(accentColorProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: LinkaBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(accent, isDark),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    children: [
                      const SizedBox(height: 24),
                      _buildImagePicker(accent),
                      const SizedBox(height: 32),
                      _buildTextField(
                        controller: _nameController,
                        label: 'Group Name',
                        icon: Icons.group_rounded,
                        accent: accent,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 14),
                      _buildTextField(
                        controller: _descController,
                        label: 'Description (Optional)',
                        icon: Icons.info_outline_rounded,
                        accent: accent,
                        isDark: isDark,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 32),
                      _buildMemberSection(accent, isDark),
                    ],
                  ),
                ),
              ),
              _buildCreateButton(accent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(Color accent, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
            bottom: BorderSide(color: accent.withValues(alpha: 0.12), width: 1)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon:
                Icon(Icons.arrow_back_ios_new_rounded, color: accent, size: 20),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Create New Group',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
              ),
              Text(
                '${_selectedUsers.length} member${_selectedUsers.length != 1 ? 's' : ''} selected',
                style: TextStyle(fontSize: 12, color: accent),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImagePicker(Color accent) {
    final hasImage = _groupImage != null;
    return Center(
      child: GestureDetector(
        onTap: _pickImage,
        child: AnimatedBuilder(
          animation: _avatarPulse,
          builder: (_, child) {
            return Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: accent.withOpacity(
                        hasImage ? 0.0 : 0.15 + _avatarPulse.value * 0.15),
                    blurRadius: 20,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: child,
            );
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircleAvatar(
                radius: 54,
                backgroundColor: accent.withValues(alpha: 0.12),
                backgroundImage:
                    _groupImage != null ? FileImage(_groupImage!) : null,
                child: _groupImage == null
                    ? Icon(Icons.group_rounded, size: 48, color: accent)
                    : null,
              ),
              Positioned(
                bottom: 2,
                right: 2,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        width: 2),
                  ),
                  child: const Icon(Icons.camera_alt_rounded,
                      color: Colors.white, size: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color accent,
    required bool isDark,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: accent.withValues(alpha: 0.7), fontSize: 13),
        prefixIcon: Icon(icon, color: accent.withValues(alpha: 0.7), size: 20),
        filled: true,
        fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: accent.withValues(alpha: 0.1), width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        contentPadding: EdgeInsets.symmetric(
            horizontal: 16, vertical: maxLines > 1 ? 14 : 0),
      ),
    );
  }

  Widget _buildMemberSection(Color accent, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.person_add_rounded, color: accent, size: 18),
            ),
            const SizedBox(width: 10),
            const Text('Add Members',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ],
        ),
        const SizedBox(height: 14),
        _buildSearchBar(accent, isDark),
        if (_foundUser != null) _buildFoundUserTile(accent, isDark),
        if (_selectedUsers.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              Icon(Icons.check_circle_rounded, color: accent, size: 16),
              const SizedBox(width: 6),
              Text('Selected (${_selectedUsers.length})',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                _selectedUsers.map((u) => _buildUserChip(u, accent)).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildSearchBar(Color accent, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.15), width: 1),
      ),
      child: TextField(
        controller: _phoneController,
        onChanged: _searchUser,
        keyboardType: TextInputType.phone,
        decoration: InputDecoration(
          hintText: 'Search by phone number...',
          hintStyle: const TextStyle(fontSize: 13),
          prefixIcon:
              Icon(Icons.search_rounded, color: accent.withValues(alpha: 0.6)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      ),
    );
  }

  Widget _buildFoundUserTile(Color accent, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.2), width: 1),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: accent.withValues(alpha: 0.1),
          backgroundImage: _foundUser!['profile_image'] != null
              ? NetworkImage(_foundUser!['profile_image'])
              : null,
          child: _foundUser!['profile_image'] == null
              ? Icon(Icons.person, color: accent)
              : null,
        ),
        title: Text(_foundUser!['username'] ?? 'User',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(_foundUser!['phone'] ?? '',
            style: const TextStyle(fontSize: 12)),
        trailing: GestureDetector(
          onTap: () {
            if (!_selectedUsers.any((u) => u['id'] == _foundUser!['id'])) {
              setState(() {
                _selectedUsers.add(_foundUser!);
                _foundUser = null;
                _phoneController.clear();
              });
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text('Add',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w900)),
          ),
        ),
      ),
    );
  }

  Widget _buildUserChip(Map<String, dynamic> user, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.2), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: accent.withValues(alpha: 0.2),
            backgroundImage: user['profile_image'] != null
                ? NetworkImage(user['profile_image'])
                : null,
            child: user['profile_image'] == null
                ? Icon(Icons.person, size: 12, color: accent)
                : null,
          ),
          const SizedBox(width: 6),
          Text(user['username'] ?? 'User',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: accent)),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => setState(() => _selectedUsers.remove(user)),
            child: Icon(Icons.close_rounded, size: 14, color: accent),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateButton(Color accent) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: [
                accent,
                Color.lerp(accent, Colors.purple, 0.35)!,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: _isCreating ? null : _createGroup,
            icon: _isCreating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Icon(Icons.group_add_rounded, size: 20),
            label: Text(
              _isCreating ? 'Creating...' : 'Create Group',
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3),
            ),
          ),
        ),
      ),
    );
  }
}

