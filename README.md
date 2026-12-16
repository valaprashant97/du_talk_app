# DuTalk

An AI-powered desktop communication practice and mock interview platform built with Flutter. DuTalk helps students and job seekers practice **Mock Interviews** and **English Conversations** with real-time speech-to-text, text-to-speech AI coaching, detailed transcript evaluations, and progress analytics.

---

## Windows Setup Download

Download the latest Windows installer (`DuTalk_Setup.exe`) from Google Drive:

- **Windows Setup Folder:** [Download DuTalk for Windows](https://drive.google.com/drive/folders/1ajyeHf9vQDOZM2b1_dUcrLKW9LoJTwba)

Run `DuTalk_Setup.exe` and follow the installer wizard to install DuTalk on Windows.

---

## Post-Installation Setup (Windows)

After installing and launching DuTalk, open **Settings** from the left sidebar to configure your AI provider and offline Voice Recognition (STT):

### 1. AI Intelligence Provider Setup (Choose Ollama or OpenRouter)

#### Option A: Ollama (Local On-Device AI)

1. Download and install [Ollama for Windows](https://ollama.com/download).
2. Open PowerShell or Command Prompt and pull a model (for example):
   ```bash
   ollama pull llama3.2:1b
   ```
3. Make sure Ollama is running locally (default URL: `http://localhost:11434`).
4. In DuTalk, go to **Settings → AI Intelligence Provider** and select **Ollama**.
5. Keep **Base URL** as `http://localhost:11434` (or enter your custom Ollama URL).
6. Click **Refresh** beside **Model Name** to detect installed models, or type your model tag (e.g., `llama3.2:1b`).
7. Click **Test Connection** to verify the model is reachable, then click **Save Settings**.

#### Option B: OpenRouter (Cloud API)

1. Sign in at [OpenRouter](https://openrouter.ai/) and create an API key (`sk-or-v1-...`).
2. In DuTalk, go to **Settings → AI Intelligence Provider** and select **OpenRouter**.
3. Enter your key in the **API Key** field (stored with local encryption).
4. Enter or confirm the **Model Name** (e.g., `google/gemma-4-26b-a4b-it:free`).
5. Click **Test Connection** to verify your key and model, then click **Save Settings**.

---

### 2. Voice Recognition (STT) Setup

DuTalk uses offline Whisper models for speech-to-text:

1. Go to **Settings → Voice Recognition**.
2. Select your preferred quality tier:
   - **Low** (`tiny.en`) — fastest, smallest download
   - **Medium** (`base.en`) — balanced speed and accuracy
   - **High** (`small.en`) — highest accuracy, larger download
3. Click **Download** on the model status bar to download the selected Whisper model.
4. Wait for the download to complete until the status shows **Ready**.
5. Allow **Microphone access** for DuTalk in Windows Privacy Settings if prompted.

---

## Features

- **Two Practice Modes (`Start Practice Session`)**
  - **Mock Interview:** Configure education/course, interview type, target job role, optional target company, and soft skills evaluation focus.
  - **English Conversation:** Practice natural spoken English with an interactive AI coach.
- **Flexible AI Intelligence Providers**
  - **Ollama (Local):** Run on-device LLMs via configurable Base URL (default `http://localhost:11434`) with automatic installed-model detection and refresh.
  - **OpenRouter (Cloud):** Connect using your OpenRouter API key.
- **Offline Speech-to-Text (`Voice Recognition`)**
  - Powered by `whisper_ggml` with selectable quality tiers: **Low** (`tiny.en`), **Medium** (`base.en`), and **High** (`small.en`), plus in-app model download and management.
- **AI Coach Voice (Text-to-Speech)**
  - Powered by `flutter_tts` with **Male Voice / Female Voice** selection, volume and speech-speed sliders, mute toggle, and live voice testing.
- **Session Evaluation & PDF Reports**
  - Detailed post-session scoring and feedback in **Review & Feedback**, with exportable PDF reports (`pdf` + `share_plus`).
- **Progress Tracking & Student Profile**
  - Track completed sessions, average overall score, practice time, and average messages across **Last 7 Days**, **Last 30 Days**, and **All Time**, and filter **Recent Feedback** by **All**, **Interviews**, or **English**.
  - Onboarding and editable student profile persisted locally.
- **Desktop-First UI**
  - Frameless desktop window (`window_manager`, minimum `800x600`), responsive layouts, and **System Default**, **Light**, and **Dark** theme modes.

---

## Tech Stack

- **Framework:** Flutter (Dart SDK `^3.12.2`)
- **State Management & Routing:** `get` (GetX), `get_storage`
- **Local Database:** `sqflite`, `sqflite_common_ffi`
- **Networking:** `dio`
- **Speech & Audio:** `whisper_ggml`, `record`, `flutter_tts`, `permission_handler`
- **Desktop & UI:** `window_manager`, `fl_chart`, `contribution_heatmap`, `flutter_svg`
- **Reporting:** `pdf`, `share_plus`

---

## Project Structure

```text
lib/
├── main.dart
└── app/
    ├── ai/                  # AI agents & prompt builders
    ├── core/
    │   ├── colors/          # Light & dark color palettes
    │   ├── config/          # App configuration
    │   ├── constants/       # Spacing, STT, and app constants
    │   ├── theme/           # ThemeData definitions
    │   ├── typography/      # Typography styles
    │   ├── utils/           # Audio VAD & helpers
    │   └── widgets/         # Shared UI components (ResponsiveSectionHeader, dropdowns, dialogs, snackbars)
    ├── data/                # Database, models, and enums
    ├── modules/
    │   ├── home/            # Navigation shell & chat history sidebar
    │   ├── interview_session/
    │   ├── profile/
    │   ├── progress/
    │   ├── review_feedback/
    │   ├── session/
    │   ├── settings/
    │   └── splash/
    ├── routes/              # GetX route definitions
    └── services/            # AI, STT, TTS, evaluation, and PDF services
```

---

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart `^3.12.2`)
- Visual Studio with **Desktop development with C++** (for Windows builds)
- *(Optional for local AI)* [Ollama](https://ollama.com/) running locally, or an [OpenRouter](https://openrouter.ai/) API key

### Installation

```bash
git clone https://github.com/valaprashant97/du_talk_app.git
cd du_talk_app
flutter pub get
```

### Run the App (Windows)

```bash
flutter run -d windows
```

---

## Development & Build

### Run Tests

```bash
flutter test
```

### Static Analysis

```bash
flutter analyze
```

### Build Windows Release

```bash
flutter build windows --release
```

---

## License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.

---