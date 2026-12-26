# DuTalk — Technical Documentation

Technical reference for developers contributing to, building, or extending **DuTalk** (`du_talk_app`, version `1.0.0+1`).

---

## Tech Stack & Packages

- **Framework:** Flutter (Dart SDK `^3.12.2`, Material Design)
- **Primary Target:** Desktop (Windows primary; macOS & Linux runner scaffolding included; Android scaffolding present)

### Runtime Dependencies (`pubspec.yaml`)

| Category | Package | Version | Purpose |
| :--- | :--- | :--- | :--- |
| State Management & Routing | `get` | `^4.7.3` | Reactive state (`Rx`), dependency injection (`GetxService`/`Bindings`), named routing & middleware |
| Lightweight Storage | `get_storage` | `^2.1.1` | Fast key-value preferences cache (TTS, STT model selection, AI settings) |
| Local Database | `sqflite` | `^2.4.5` | SQLite API and schema management |
| Desktop SQLite FFI | `sqflite_common_ffi` | `^2.4.5` | FFI SQLite engine for Windows, macOS, Linux, and unit tests |
| Path Helpers | `path`, `path_provider` | `^1.9.1`, `^2.1.6` | OS application support, documents, downloads, and temp directories |
| Networking | `dio` | `^5.11.1` | HTTP/streaming (SSE & NDJSON) requests for Ollama/OpenRouter and Whisper model downloads |
| Offline STT | `whisper_ggml` | `^2.10.0` | Local Whisper.cpp speech-to-text inference |
| Native Interop | `ffi` | `^2.1.3` | Direct FFI call to `whisper_ggml.dll` on Windows inside an isolate |
| Audio Capture | `record` | `^7.1.2` | 16 kHz mono PCM16 microphone stream recording (with WAV fallback) |
| Permissions | `permission_handler` | `^13.0.2` | Runtime microphone permission checks/requests |
| Text-to-Speech | `flutter_tts` | `^4.2.5` | Cross-platform TTS synthesis (with custom native Windows channel & Linux CLI engine fallback) |
| Desktop Window | `window_manager` | `^0.5.2` | Frameless desktop window and minimum size (`800×600`) |
| Charts & Visualizations | `fl_chart`, `contribution_heatmap` | `^1.2.0`, `^0.6.0` | Analytics visuals and daily activity heatmap |
| Icons & Assets | `cupertino_icons`, `flutter_svg` | `^1.0.8`, `^2.3.0` | Iconography and SVG rendering |
| Reporting & Sharing | `pdf`, `share_plus` | `^3.13.1`, `^13.3.1` | Offline A4 PDF generation and OS share sheet integration |

### Dev Dependencies

- `flutter_test` (SDK)
- `flutter_lints` (`^6.0.0`)
- `flutter_launcher_icons` (`^0.14.4`) — configured to generate desktop icons from `assets/app_logo/logo.png`

---

## Folder Structure

```text
du_talk_app/
├── assets/
│   └── app_logo/                   # App logo (used in UI, launcher icons, and PDF reports)
├── lib/
│   ├── main.dart                   # App bootstrap (window, storage, SQLite, AI/TTS/STT services)
│   └── app/
│       ├── ai/                     # Modular AI conversation & evaluation engine
│       │   ├── ai_client.dart      # Shared Dio transport (streaming SSE/NDJSON, retries, cancellation)
│       │   ├── conversation_agent.dart
│       │   ├── agents/             # InterviewAgent, EnglishPartnerAgent, EvaluationReportParser
│       │   ├── configs/            # InterviewConfig, EnglishConfig
│       │   ├── memory/             # InterviewMemory, EnglishMemory
│       │   └── prompts/            # InterviewPromptBuilder, EnglishPromptBuilder
│       ├── core/
│       │   ├── colors/             # Light & dark theme palettes (AppColors)
│       │   ├── constants/          # AppConstants, AppSpacing, SttConstants (VAD & filtering thresholds)
│       │   ├── theme/              # AppTheme (lightTheme / darkTheme)
│       │   ├── typography/         # AppTypography
│       │   ├── utils/              # AudioVadAnalyzer, TranscriptValidator, KaraokeWordMapper,
│       │   │                       #   TtsTextCleaner, TextSanitizer, SecureStorageUtil,
│       │   │                       #   ProfileValidator, DateTimeUtils
│       │   └── widgets/            # Shared UI (AppDropdown, AppProgressDialog, AppSnackbar, ResponsiveSectionHeader)
│       ├── data/
│       │   ├── database/
│       │   │   ├── app_database.dart         # Singleton SQLite init, FFI setup, migrations, backup/restore
│       │   │   ├── app_database_service.dart # GetxService facade over DAOs
│       │   │   ├── database_constants.dart   # Table/column names and DDL statements
│       │   │   └── daos/                     # UserProfileDao, ChatSessionDao, TranscriptMessageDao,
│       │   │                                 #   SessionMetricsDao, AppSettingsDao
│       │   ├── enums/              # AiProvider, PracticeModule, InterviewType, DifficultyLevel, etc.
│       │   └── models/             # ProfileModel, ChatSessionItem, TranscriptMessage
│       ├── middleware/             # AuthMiddleware, RouteLogMiddleware
│       ├── modules/                # Feature modules (bindings / controllers / views / widgets)
│       │   ├── home/               # Shell layout, collapsible desktop sidebar, chat history list
│       │   ├── interview_session/  # Live voice conversation screen, transcript panel, end-session dialog
│       │   ├── profile/            # Profile display/edit, onboarding setup dialog, activity heatmap
│       │   ├── progress/           # Time-period stats, trend deltas, module filters, recent feedback list
│       │   ├── review_feedback/    # Post-session scorecard, insights, strong/weak answers, PDF export/share
│       │   ├── session/            # Practice mode selector, Mock Interview & English Conversation config forms
│       │   ├── settings/           # Appearance, AI provider, Whisper STT manager, AI voice settings
│       │   └── splash/             # Startup screen
│       ├── routes/                 # AppRoutes & AppPages (GetX route registry)
│       └── services/               # Long-lived app services
│           ├── ai_service.dart             # Provider config, Ollama detection, model list, test & chat orchestration
│           ├── evaluation_config.dart      # Evaluation metric definitions & max scores
│           ├── prompt_templates.dart       # Shared prompt templates
│           ├── report_pdf_service.dart     # Offline PDF report builder, Downloads writer & share helper
│           ├── transcript_evaluator.dart   # Session evaluation orchestration & result models
│           ├── tts_service.dart            # Cross-platform TTS, sentence queue, voice scoring, karaoke progress
│           └── whisper_stt_service.dart    # Whisper model manager, recording, VAD gating & transcription
├── test/                           # Unit, widget, and integration tests
├── windows/                        # Windows runner (includes custom windows_tts_channel.cpp/.h)
├── macos/                          # macOS runner
├── linux/                          # Linux runner
├── android/                        # Android runner
├── analysis_options.yaml
└── pubspec.yaml
```

---

## Architecture & Data Storage

### Application Architecture

- **Pattern:** Feature-modular **GetX** architecture (`Binding` + `Controller` + `View` + `widgets/`).
- **Startup Initialization (`lib/main.dart`):**
  1. Configures desktop frameless window & minimum size (`800×600`) via `window_manager` (skipped under `FLUTTER_TEST`).
  2. Initializes `GetStorage`.
  3. Initializes `sqflite_common_ffi` and registers permanent `AppDatabaseService`.
  4. Registers permanent `AiService`, `TtsService`, and `WhisperSttService`.
- **Routing (`lib/app/routes/app_pages.dart`):**
  - Routes: `/`, `/home`, `/sessions`, `/progress`, `/profile`, `/settings`, `/interview-session`, `/review-feedback`.
  - Protected routes attach `AuthMiddleware` and `RouteLogMiddleware`.

### AI Engine (`lib/app/ai/` & `lib/app/services/ai_service.dart`)

- Supports two providers (`AiProvider` enum):
  - **Ollama (local):** Default base URL `http://localhost:11434`, no API key required, supports local binary/service status check and installed model discovery.
  - **OpenRouter (cloud):** Default base URL `https://openrouter.ai/api/v1`, requires API key, default model `google/gemma-4-26b-a4b-it:free` with ordered free-model fallbacks.
- `AiClient` manages a reused `Dio` instance with:
  - Streaming SSE / NDJSON parsing
  - Request cancellation via `AiCancellationHandle`
  - Timeouts, single transient retry, and reasoning suppression options
- Specialized agents (`InterviewAgent`, `EnglishPartnerAgent`) pair per-mode configs, prompt builders, and memory trackers.
- `TranscriptEvaluator` and `EvaluationReportParser` convert completed transcripts into structured scores, strengths, areas to improve, actionable tips, and answer-level feedback.

### Speech-to-Text (STT) Pipeline (`whisper_stt_service.dart`)

- Manages three offline English Whisper models (`WhisperSttModel`):
  - **Low:** `tiny.en` (`ggml-tiny.en.bin`, ~75 MB)
  - **Medium:** `base.en` (`ggml-base.en.bin`, ~142 MB)
  - **High:** `small.en` (`ggml-small.en.bin`, ~466 MB)
- Models are downloaded from Hugging Face with progress reporting, cancellation, size validation, and deletion support.
- On Windows, native inference calls `whisper_ggml.dll` via `dart:ffi` inside `Isolate.run(...)`.
- Audio is captured at 16 kHz mono PCM16 and passed through:
  - **Gate 1 — VAD (`AudioVadAnalyzer`):** Ambient noise-floor calibration (~400 ms), minimum voiced speech check (~350 ms), silence auto-stop (9 s), and Auto Mode trailing end-of-speech detection (1.5 s).
  - **Gate 2 — Transcript Validation (`TranscriptValidator`):** Confidence checks, script ratio checks, and Whisper hallucination/artifact phrase filtering (`SttConstants`).

### Text-to-Speech (TTS) Pipeline (`tts_service.dart`)

- Uses a custom native `MethodChannel('du_talk/windows_tts')` on Windows (`windows/runner/windows_tts_channel.cpp`), `flutter_tts` on macOS, and a CLI engine wrapper (`spd-say` / `espeak-ng` / `espeak`) on Linux.
- Supports sentence-by-sentence streaming queue playback (`beginTurnSpeech` / `enqueueSentence`).
- Cleans raw AI markdown/symbols before speaking via `TtsTextCleaner`.
- Maps native word-progress callbacks to visible text via `KaraokeWordMapper` for live word highlighting.
- Automatically scores and picks the best available male/female system voice.

### Data Storage

#### 1. SQLite Database (`dutalk_app.db`, schema version `1`)

Stored under the platform application support directory on desktop (`inMemoryDatabasePath` during tests), with `PRAGMA foreign_keys = ON`. Includes integrity check (`PRAGMA integrity_check`), atomic backup (`VACUUM INTO`), and verified restore utilities.

| Table | Primary Key | Key Columns / Notes |
| :--- | :--- | :--- |
| `user_profile` | `id` (`INTEGER`) | `full_name`, `programme`, `enrollment_no`, `semester`, `batch`, `roll_no`, `email`, `phone_number`, `updated_at` |
| `chat_sessions` | `id` (`TEXT`) | `title`, `module`, `updated_at` (indexed DESC), `start_time`, `end_time`, `score`, `message_count`, `summary`, `strengths`, `areas_to_improve` |
| `transcript_messages` | `id` (`TEXT`) | `session_id` (FK -> `chat_sessions.id` `ON DELETE CASCADE`), `is_ai`, `sender_name`, `text`, `timestamp`, `created_at` (indexed) |
| `session_metrics` | `id` (`INTEGER AUTOINCREMENT`) | `session_id` (FK -> `chat_sessions.id` `ON DELETE CASCADE`), `title`, `score`, `icon_code_point`, `status` (indexed) |
| `app_settings` | `key` (`TEXT`) | `value` (`TEXT`) — persists theme mode, TTS preferences, active AI provider, and selected Whisper model |

#### 2. Key-Value & Encrypted Values

- `GetStorage` caches lightweight settings for fast synchronous startup reads.
- `SecureStorageUtil` encrypts sensitive values such as the OpenRouter API key locally.

---

## Setup, Run & Build

### Prerequisites

- **Flutter SDK** compatible with Dart SDK `^3.12.2`
- **Visual Studio** with **Desktop development with C++** (required for Windows desktop builds)
- *(Optional for local AI)* **Ollama** installed and running at `http://localhost:11434` (e.g., `ollama pull llama3.2:1b`)
- *(Optional for cloud AI)* An **OpenRouter** API key

### 1. Clone & Install Dependencies

```bash
git clone https://github.com/valaprashant97/du_talk_app.git
cd du_talk_app
flutter pub get
```

### 2. Run in Development (Windows)

```bash
flutter run -d windows
```

### 3. Run Tests

```bash
flutter test
```

### 4. Run Static Analysis

```bash
flutter analyze
```

### 5. Build Release Executable (Windows)

```bash
flutter build windows --release
```

---

## License

This project is licensed under the **MIT License** — see [LICENSE](LICENSE).
