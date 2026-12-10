enum AiProvider {
  ollama,
  openRouter;

  String get label {
    switch (this) {
      case AiProvider.ollama:
        return 'Ollama (Local API)';
      case AiProvider.openRouter:
        return 'OpenRouter (Cloud API)';
    }
  }

  String get shortLabel {
    switch (this) {
      case AiProvider.ollama:
        return 'Ollama';
      case AiProvider.openRouter:
        return 'OpenRouter';
    }
  }

  String get displayName => shortLabel;

  String get defaultBaseUrl {
    switch (this) {
      case AiProvider.ollama:
        return 'http://localhost:11434';
      case AiProvider.openRouter:
        return 'https://openrouter.ai/api/v1';
    }
  }

  String get defaultModel {
    switch (this) {
      case AiProvider.ollama:
        return 'llama3.2';
      case AiProvider.openRouter:
        return 'google/gemma-4-26b-a4b-it:free';
    }
  }

  bool get requiresApiKey {
    switch (this) {
      case AiProvider.ollama:
        return false;
      case AiProvider.openRouter:
        return true;
    }
  }

  List<String> get recommendedModels {
    switch (this) {
      case AiProvider.ollama:
        return const [
          'qwen3.5:4b',
          'qwen3.5:9b',
          'qwen3.5:27b',
          'llama3.2',
          'llama3.1',
          'mistral',
          'deepseek-r1',
          'phi3',
          'gemma2',
        ];
      case AiProvider.openRouter:
        return const [
          'nvidia/nemotron-3.5-lightning:free',
          'google/gemma-4-26b-a4b-it:free',
          'google/gemma-4-31b-it:free',
          'openrouter/free',
        ];
    }
  }
}
