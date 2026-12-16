# DuTalk

An AI-powered desktop communication practice and mock interview platform built with Flutter. DuTalk helps students and job seekers practice **Mock Interviews** and **English Conversations** with real-time speech-to-text, text-to-speech AI coaching, detailed transcript evaluations, and progress analytics.

---

## Windows Setup Download

Download the latest Windows installer (`DuTalk_Setup.exe`) from Google Drive:

- **Windows Setup Folder:** [Download DuTalk for Windows](https://drive.google.com/drive/folders/1ajyeHf9vQDOZM2b1_dUcrLKW9LoJTwba)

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