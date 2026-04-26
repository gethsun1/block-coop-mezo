import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:reown_appkit/reown_appkit.dart';

class NativeDeepLinkHandler {
  NativeDeepLinkHandler._();

  static const _methodChannel = MethodChannel(
    'com.example.blockcoop_mezo/methods',
  );
  static const _eventChannel = EventChannel(
    'com.example.blockcoop_mezo/events',
  );

  static IReownAppKitModal? _appKitModal;
  static bool _listening = false;
  static String? _lastHandledLink;

  static void attach(IReownAppKitModal appKitModal) {
    if (kIsWeb) {
      return;
    }

    _appKitModal = appKitModal;
    if (_listening) {
      return;
    }

    _eventChannel.receiveBroadcastStream().listen(_onLink, onError: _onError);
    _listening = true;
  }

  static Future<void> checkInitialLink() async {
    if (kIsWeb) {
      return;
    }

    try {
      final initialLink = await _methodChannel.invokeMethod<String>(
        'initialLink',
      );
      if (initialLink != null && initialLink.isNotEmpty) {
        await _onLink(initialLink);
      }
    } catch (_) {
      // Ignore missing initial-link state.
    }
  }

  static Future<void> _onLink(dynamic link) async {
    final modal = _appKitModal;
    if (modal == null || link == null) {
      return;
    }

    final normalizedLink = link.toString();
    if (normalizedLink.isEmpty || normalizedLink == _lastHandledLink) {
      return;
    }

    _lastHandledLink = normalizedLink;
    await modal.dispatchEnvelope(normalizedLink);
  }

  static void _onError(dynamic _) {}
}
