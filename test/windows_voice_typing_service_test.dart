import 'dart:io' show Platform;
import 'package:du_talk_app/app/services/windows_voice_typing_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.dutalk.app/voice_typing');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('WindowsVoiceTypingService', () {
    test('isSupported matches Platform.isWindows', () {
      expect(WindowsVoiceTypingService.isSupported, equals(Platform.isWindows));
    });

    test('triggerVoiceTyping invokes native triggerVoiceTyping method', () async {
      var invoked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'triggerVoiceTyping') {
              invoked = true;
              return true;
            }
            return null;
          });

      final result = await WindowsVoiceTypingService.triggerVoiceTyping();
      if (Platform.isWindows) {
        expect(invoked, isTrue);
        expect(result, isTrue);
      } else {
        expect(invoked, isFalse);
        expect(result, isFalse);
      }
    });

    test('triggerVoiceTyping returns false when platform throws', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            throw PlatformException(code: 'SEND_INPUT_FAILED');
          });

      final result = await WindowsVoiceTypingService.triggerVoiceTyping();
      expect(result, isFalse);
    });
  });
}
