
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/data_saver/data_saver_repository.dart';
import '../../../../shared/widgets/linka_background.dart';
import '../../../../core/widgets/linka_back_button.dart';

class DataSettingsScreen extends ConsumerWidget {
  const DataSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataSaver = ref.watch(dataSaverProvider);
    final theme = Theme.of(context);
    final usagePercent = (dataSaver.dailyUsageMB / dataSaver.dailyLimitMB).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        leading: const LinkaBackButton(),
        title: const Text('Data Usage & Saver', 
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)
        ),
        centerTitle: true,
      ),
      body: LinkaBackground(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _buildUsageCard(dataSaver, usagePercent, theme),
            const SizedBox(height: 32),
            _buildDataSaverToggle(ref, dataSaver, theme),
            const SizedBox(height: 32),
            _buildStrategyInfo(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildUsageCard(DataSaverState state, double percent, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Daily Data Usage', 
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey)
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(state.dailyUsageMB.toStringAsFixed(2), 
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 6, left: 4),
                child: Text('MB', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
              ),
              const Spacer(),
              Text('Limit: ${state.dailyLimitMB.toInt()}MB', 
                style: const TextStyle(fontWeight: FontWeight.bold)
              ),
            ],
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 12,
              backgroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.05),
              valueColor: AlwaysStoppedAnimation<Color>(
                percent > 0.9 ? Colors.red : theme.colorScheme.primary
              ),
            ),
          ),
          if (percent >= 1.0)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: Colors.orange, size: 16),
                  SizedBox(width: 8),
                  Text('Daily Limit Reached - Ultra Mode Active',
                      style: TextStyle(
                          color: Colors.orange,
                          fontSize: 11,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDataSaverToggle(WidgetRef ref, DataSaverState state, ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: SwitchListTile(
        value: state.isEnabled,
        onChanged: (val) => ref.read(dataSaverProvider.notifier).toggleDataSaver(val),
        title: const Text('Ultra Data Saver', style: TextStyle(fontWeight: FontWeight.w900)),
        subtitle: const Text('Reduces image quality and prevents auto-downloads.'),
        secondary: Icon(Icons.speed_rounded, color: state.isEnabled ? Colors.green : Colors.grey),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
    );
  }

  Widget _buildStrategyInfo(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('STRATEGY: ULTRA SAVER', 
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 1.2, color: Colors.grey)
        ),
        const SizedBox(height: 16),
        _buildInfoItem(Icons.chat_bubble_outline, 'Chat: Text-only by default', theme),
        _buildInfoItem(Icons.image_outlined, 'Images: High compression (50KB)', theme),
        _buildInfoItem(Icons.article_outlined, 'Ads: Lightweight thumbnails', theme),
        _buildInfoItem(Icons.sync_disabled, 'Sync: Manual only', theme),
      ],
    );
  }

  Widget _buildInfoItem(IconData icon, String text, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary.withValues(alpha: 0.7)),
          const SizedBox(width: 12),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }
}

