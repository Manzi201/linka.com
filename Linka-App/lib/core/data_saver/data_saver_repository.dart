
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final dataSaverProvider = StateNotifierProvider<DataSaverNotifier, DataSaverState>((ref) {
  return DataSaverNotifier();
});

class DataSaverState {
  final bool isEnabled;
  final double dailyUsageMB;
  final double dailyLimitMB;

  DataSaverState({
    required this.isEnabled,
    required this.dailyUsageMB,
    required this.dailyLimitMB,
  });

  DataSaverState copyWith({
    bool? isEnabled,
    double? dailyUsageMB,
    double? dailyLimitMB,
  }) {
    return DataSaverState(
      isEnabled: isEnabled ?? this.isEnabled,
      dailyUsageMB: dailyUsageMB ?? this.dailyUsageMB,
      dailyLimitMB: dailyLimitMB ?? this.dailyLimitMB,
    );
  }
}

class DataSaverNotifier extends StateNotifier<DataSaverState> {
  DataSaverNotifier() : super(DataSaverState(
    isEnabled: false,
    dailyUsageMB: 0.0,
    dailyLimitMB: 50.0,
  )) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final isEnabled = prefs.getBool('data_saver_enabled') ?? false;
    final lastReset = prefs.getString('data_saver_last_reset');
    final today = DateTime.now().toIso8601String().split('T')[0];
    
    double usage = prefs.getDouble('data_saver_usage') ?? 0.0;
    
    if (lastReset != today) {
      usage = 0.0;
      await prefs.setString('data_saver_last_reset', today);
      await prefs.setDouble('data_saver_usage', usage);
    }

    state = state.copyWith(
      isEnabled: isEnabled,
      dailyUsageMB: usage,
    );
  }

  Future<void> toggleDataSaver(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('data_saver_enabled', value);
    state = state.copyWith(isEnabled: value);
  }

  Future<void> addUsage(double mb) async {
    final usage = state.dailyUsageMB + mb;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('data_saver_usage', usage);
    
    // Auto-enable data saver if limit reached
    bool shouldEnable = state.isEnabled;
    if (usage >= state.dailyLimitMB && !state.isEnabled) {
      shouldEnable = true;
      await prefs.setBool('data_saver_enabled', true);
    }

    state = state.copyWith(
      dailyUsageMB: usage,
      isEnabled: shouldEnable,
    );
  }
}
