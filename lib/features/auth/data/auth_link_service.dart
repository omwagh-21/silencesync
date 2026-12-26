import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lightweight bridge for receiving incoming Firebase email verification links
/// from Android App Links without requiring extra third-party packages.
class AuthLinkService {
  AuthLinkService._();

  static const MethodChannel _channel =
      MethodChannel('com.example.silencesync/auth_links');

  static final AuthLinkService instance = AuthLinkService._();

  final StreamController<String> _linkController =
      StreamController<String>.broadcast();
  bool _initialized = false;

  /// Stream of incoming deep-link URLs delivered while the app is running.
  Stream<String> get linkStream => _linkController.stream;

  void _ensureHandler() {
    if (_initialized) return;
    _initialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLink') {
        final link = call.arguments;
        if (link is String && link.isNotEmpty) {
          _linkController.add(link);
        }
      }
    });
  }

  /// Returns the cold-start email verification link (if the app was opened from one)
  /// and starts listening for links arriving while the app is open.
  Future<String?> getInitialLink() async {
    _ensureHandler();
    if (kIsWeb) {
      final href = Uri.base.toString();
      return href.contains('oobCode=') ? href : null;
    }
    try {
      final link = await _channel.invokeMethod<String>('getInitialLink');
      return (link != null && link.isNotEmpty) ? link : null;
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }
}
