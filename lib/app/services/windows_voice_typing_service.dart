import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/services.dart';

/// Bridges Flutter to the native Windows runner to trigger the built-in
/// Windows Voice Typing overlay (Win + H).
class WindowsVoiceTypingService {
  WindowsVoiceTypingService._();

  static const MethodChannel _channel = MethodChannel(
    'com.dutalk.app/voice_typing',
  );

  /// Whether the current runtime platform supports Windows Voice Typing.
  static bool get isSupported => !kIsWeb && Platform.isWindows;

  /// Simulates Win + H on Windows so the OS Voice Typing bar opens (or closes)
  /// and types into the currently focused text input field.
  static Future<bool> triggerVoiceTyping() async {
    if (!isSupported) return false;
    try {
      final result = await _channel.invokeMethod<bool>('triggerVoiceTyping');
      return result ?? false;
    } on MissingPluginException catch (e) {
      debugPrint('[WindowsVoiceTypingService] Channel not available: $e');
      return false;
    } on PlatformException catch (e) {
      debugPrint('[WindowsVoiceTypingService] Failed to trigger Win+H: $e');
      return false;
    }
  }
}
