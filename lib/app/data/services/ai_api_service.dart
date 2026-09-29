import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

class AiApiService extends GetxService {
  static AiApiService get to => Get.find<AiApiService>();

  final RxBool isInitialized = false.obs;
  final RxBool isLoading = false.obs;
  final RxnString apiError = RxnString();

  String _apiKey = '';

  String get apiKey => _apiKey;

  @override
  void onInit() {
    super.onInit();
    _initDotEnv();
  }

  Future<void> _initDotEnv() async {
    try {
      await dotenv.load(fileName: ".env");
      _apiKey = dotenv.env['AI_API_KEY'] ?? '';
      isInitialized.value = true;
    } catch (e) {
      debugPrint('DotEnv load notice: $e');
      _apiKey = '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';
      isInitialized.value = true;
    }
  }

  Future<String> generateResponse({
    required String prompt,
    List<Map<String, String>> history = const [],
    String? systemPrompt,
  }) async {
    if (_apiKey.isEmpty) {
      return _getFallbackResponse(prompt);
    }

    isLoading.value = true;
    apiError.value = null;

    final url = Uri.parse('https://openrouter.ai/api/v1/chat/completions');

    final messages = <Map<String, String>>[];
    final sysPrompt = systemPrompt ??
        'You are DuTalk AI, an expert English fluency and technical mock interview coach. Keep your responses concise, constructive, articulate, and encouraging (2-4 sentences).';

    messages.add({'role': 'system', 'content': sysPrompt});

    for (final msg in history) {
      messages.add(msg);
    }
    messages.add({'role': 'user', 'content': prompt});

    try {
      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
          'HTTP-Referer': 'https://dutalk.app',
          'X-Title': 'DuTalk AI Language Companion',
        },
        body: jsonEncode({
          'model': 'google/gemini-2.0-flash-lite-001',
          'messages': messages,
          'temperature': 0.7,
          'max_tokens': 300,
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final choices = data['choices'] as List?;
        if (choices != null && choices.isNotEmpty) {
          final content = choices[0]['message']?['content']?.toString().trim();
          if (content != null && content.isNotEmpty) {
            return content;
          }
        }
      } else {
        debugPrint('AI API Error (${response.statusCode}): ${response.body}');
      }
      return _getFallbackResponse(prompt);
    } catch (e) {
      debugPrint('AI API Network Error: $e');
      apiError.value = 'Failed to fetch AI response';
      return _getFallbackResponse(prompt);
    } finally {
      isLoading.value = false;
    }
  }

  String _getFallbackResponse(String prompt) {
    final lower = prompt.toLowerCase();
    if (lower.contains('stateless') || lower.contains('stateful')) {
      return 'StatelessWidget is immutable and rebuilds when parameters change. StatefulWidget maintains a mutable State object across rebuilds, managed by the Element tree via createState().';
    } else if (lower.contains('architecture') || lower.contains('pattern')) {
      return 'Clean Architecture separates code into Domain, Data, and Presentation layers. Combining it with GetX or BLoC guarantees high testability and decoupled state.';
    } else if (lower.contains('hello') || lower.contains('hi')) {
      return 'Hello! I am ready to guide your practice session. What specific topic or technical role would you like to explore today?';
    }
    return 'That is a great perspective. Could you elaborate on how you handle state management and error boundaries in production Flutter applications?';
  }
}
