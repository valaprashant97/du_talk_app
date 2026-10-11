# DuTalk AI App

An AI-powered communication practice and mock interview platform built with Flutter.

---

## Offline Whisper Speech-to-Text (STT)

DuTalk features fully offline speech recognition using [`whisper.cpp`](https://github.com/ggerganov/whisper.cpp) via `whisper_ggml`. All speech recognition is processed locally on-device without external API calls or internet access during transcription.

### Supported Languages
The offline STT engine is optimized for:
- **English** (`en`)
- **Hindi** (`hi`)
- **Gujarati** (`gu`)

### Whisper Model Details
- **Target Model**: Whisper Base (`ggml-base.bin`, ~142 MB)
- **Local Location**: Application support directory or documents directory (e.g., `AppData\Roaming\com.example\du_talk_app\ggml-base.bin` on Windows, or app files directory on Android/iOS).

### Downloading the Model

#### Option 1: In-App Automatic Download
When opening the AI Chat screen, if the model is not detected, DuTalk displays a prompt allowing you to download the model directly. The download features real-time progress tracking, error recovery, and verification upon completion.

#### Option 2: Manual Download
You can manually download the official multilingual Whisper Base model:
1. Download `ggml-base.bin` from Hugging Face:
   ```
   https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin
   ```
2. Place `ggml-base.bin` in:
   - **Windows**: `%APPDATA%\com.example\du_talk_app\ggml-base.bin` or `%USERPROFILE%\Documents\ggml-base.bin`
   - **Android**: `/data/user/0/<package_name>/app_flutter/ggml-base.bin`

> **Note**: All `.bin`, `.gguf`, `.mlmodelc`, and recorded audio files (`.wav`, `.m4a`, `.mp3`) are included in `.gitignore` and are never committed to version control.

---

## Running and Testing

### Run Tests
```bash
flutter test
```

### Analyze Code
```bash
flutter analyze
```

### Build for Windows
```bash
flutter build windows
```

### Build for Android
```bash
flutter build apk --debug
```
