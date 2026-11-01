import 'dart:convert';

/// Helper utility to obfuscate and secure sensitive credentials (API keys)
/// before storing them in local storage.
class SecureStorageUtil {
  SecureStorageUtil._();

  static const String _salt = 'DuTalk_AI_Sec_v1_Salt_7f8a9b';

  /// Obfuscates [plainText] using XOR cipher with internal salt and Base64 encoding.
  static String encrypt(String plainText) {
    if (plainText.isEmpty) return '';
    try {
      final bytes = utf8.encode(plainText);
      final saltBytes = utf8.encode(_salt);
      final encrypted = List<int>.generate(bytes.length, (i) {
        return bytes[i] ^ saltBytes[i % saltBytes.length];
      });
      return base64.encode(encrypted);
    } catch (_) {
      return '';
    }
  }

  /// De-obfuscates [cipherText] back to plain text.
  static String decrypt(String cipherText) {
    if (cipherText.isEmpty) return '';
    try {
      final encrypted = base64.decode(cipherText);
      final saltBytes = utf8.encode(_salt);
      final decrypted = List<int>.generate(encrypted.length, (i) {
        return encrypted[i] ^ saltBytes[i % saltBytes.length];
      });
      return utf8.decode(decrypted);
    } catch (_) {
      return '';
    }
  }
}
