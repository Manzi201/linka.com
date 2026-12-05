// Stub for web platform — CallService is not supported on web
import 'package:flutter/material.dart';

class CallService {
  static CallService? _instance;
  static CallService get instance => _instance ??= CallService._();
  CallService._();

  void startListening(GlobalKey<NavigatorState> navigatorKey) {}
  void stopListening() {}
}
