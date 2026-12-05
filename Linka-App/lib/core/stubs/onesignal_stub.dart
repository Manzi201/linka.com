// Stub for web platform — OneSignal is not supported on web

class OSLogLevel {
  static const int verbose = 0;
  static const int debug = 1;
  static const int info = 2;
  static const int warn = 3;
  static const int error = 4;
  static const int none = 5;
}

class _OneSignalDebug {
  void setLogLevel(int level) {}
}

class _OneSignalNotifications {
  Future<bool?> requestPermission(bool fallbackToSettings) async => null;
}

class OneSignal {
  static final _OneSignalDebug Debug = _OneSignalDebug();
  static final _OneSignalNotifications Notifications =
      _OneSignalNotifications();

  static void initialize(String appId) {}
}
