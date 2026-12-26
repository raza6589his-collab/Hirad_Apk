import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Singleton lifecycle manager for Hirad's internal offline anatomy HTTP server.
/// Serves all bundled Three.js scripts and GLB models from `assets/anatomy/`
/// strictly over localhost with zero external network access.
class LocalAnatomyServer {
  static const int port = 18432;
  static final InAppLocalhostServer _server = InAppLocalhostServer(
    documentRoot: 'assets/anatomy',
    port: port,
  );
  static Future<String>? _startFuture;

  static String get viewerUrl => 'http://localhost:$port/viewer.html';

  /// Returns true when the native WebView platform plugin is registered (real mobile/desktop run).
  static bool get isWebViewPlatformReady =>
      !kIsWeb && InAppWebViewPlatform.instance != null;

  static Future<String> ensureStarted() {
    if (!isWebViewPlatformReady) {
      return Future.value(viewerUrl);
    }
    if (_server.isRunning()) {
      return Future.value(viewerUrl);
    }
    _startFuture ??= _startInternal();
    return _startFuture!;
  }

  static Future<String> _startInternal() async {
    try {
      if (!_server.isRunning()) {
        await _server.start();
      }
      return viewerUrl;
    } catch (e) {
      _startFuture = null;
      rethrow;
    }
  }
}
