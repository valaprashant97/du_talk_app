# DuTalk AI Behavior, Token Budget & Voice-First Test Report

## 1. Automated Verification Summary

| Check | Command | Outcome | Notes |
| --- | --- | --- | --- |
| Static Analysis | `flutter analyze` | Passed (`No issues found!` in 2.7s) | Zero errors, zero warnings across `lib/` and `test/`. |
| Full Unit, Controller & Widget Suite | `flutter test --no-pub` | Passed (`+218: All tests passed!` in 34s) | Includes existing suite + `live_conversation_streaming_ui_test.dart`, `text_sanitizer_and_tts_cleaner_test.dart`, `prompt_templates_and_ai_behavior_test.dart`, `session_controller_voice_flow_test.dart`, `vad_and_transcript_validator_test.dart`. |
| Windows Release Build | `flutter build windows --release` | Passed (`√ Built build\windows\x64\runner\Release\du_talk_app.exe` in 77.9s) | Clean release binary build incorporating live streaming UI sync and 3-gate STT/VAD pipeline. |
| Real Native Whisper FFI Pipeline | Direct FFI (`whisper_ggml.dll` + `ggml-base.en.bin`) | Passed | Reproduced old `" Thank you."` bug on 3s noise (`RMS ~0.002`), confirmed `10/10` silent/fan-noise rejections in Gate 1, and verified real Windows SAPI `"Thank you."` & long speech acceptance. |
| Live Local Ollama Benchmark | Scripted live session against `http://127.0.0.1:11434` (`gemma3:1b`) | Passed | Local environment had `gemma3:1b` installed (small local model `<= 3B` path active). |
| Live NDJSON Streaming Verification | Post-fix live streaming run against `gemma3:1b` | Passed | Verified `StreamingTextSanitizer.addChunk` + `finish()` + `TtsTextCleaner.clean()` consistency. |

---

## 2. Before vs. After (Screenshot Opening Turn & Behavior)

- **Before (Observed Issue)**: LLM generated multi-line chatty openings containing markdown/tone stage directions (`"**(Warmly and professionally)** 😊 Okay, here we go!"`), unresolved bracket placeholders (`[Candidate Name]`, `[Company Name]`), asterisks, and emojis read aloud by TTS.
- **After (Config-Built Opening + `TextSanitizer` + `TtsTextCleaner`)**:
  - **Mock Interview** (`role: Flutter Developer`, `company: Infosys`, `candidateName: Aarav Patel`):
    `"Good morning, Aarav, and welcome to your Flutter Developer interview at Infosys. Can you tell me a little about yourself?"` (`20` words, `0` LLM tokens, `0` placeholders, `0` emojis, `1` question).
  - **English Conversation** (`topic: Travel`, `difficulty: Intermediate`, `candidateName: Aarav Patel`):
    `"Hello, Aarav, great to chat with you about Travel. What is one place you would love to visit and why?"` (`20` words, `0` LLM tokens, `0` placeholders, `0` emojis, `1` question).

---

## 3. Live Local Ollama Session Transcripts & Metrics (`gemma3:1b`)

Target per prompt specification: **average reply < 40 words** and **< 80 generated tokens (`eval_count`) per turn**.

### A) Mock Interview — Full 6-Question Session (`Technical`, `Intermediate`, `B.Tech (CSE)`, `Infosys`, `Flutter/Dart/SQLite`)

- **`num_predict`**: `75` | **`num_ctx`**: `2048` | **`keep_alive`**: `10m` | **`temperature`**: `0.65` | **Small-model (`<= 3B`) few-shot example**: enabled

| Q# | Stage | Candidate Answer | AI Response (Sanitized UI & TTS-Safe) | Words | Eval Tokens | Prompt Tokens |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Greeting & Intro (local config-built) | *(Session start)* | Good morning, Aarav, and welcome to your Flutter Developer interview at Infosys. Can you tell me a little about yourself? | 20 | 0 | 0 |
| 2 | Warm-up | Hi, I am Aarav, a final-year CSE student who builds desktop and mobile Flutter apps with clean architecture. | Clean architecture is a good foundational concept for your projects. Could you briefly describe a challenge you faced while implementing it? | 21 | 24 | 266 |
| 3 | Core Question | In my DuTalk project, I used GetX for state management and SQLite FFI for local persistence on Windows. | That's interesting - how did you handle potential data consistency between the GetX state and SQLite when dealing with concurrent updates? | 21 | 26 | 317 |
| 4 | Follow-up | We kept business logic in services and controllers so the widgets stayed lightweight and testable. | So, how do you ensure that your services and controllers are properly isolated from each other, especially when dealing with data updates? | 22 | 26 | 374 |
| 5 | Core Question | We noticed slow queries on large transcripts, so we added indexed lookups and batched message inserts. | What kind of indexing strategy did you employ for the lookups, and how did you balance the benefits of indexing with the potential for increased query latency? | 27 | 31 | 406 |
| 6 | Closing | For offline voice, we isolated Whisper transcription so the UI stayed responsive during processing. | Could you elaborate on the specific techniques you used for offline voice transcription - beyond just indexing and batched inserts - to maintain responsiveness during the processing? | 27 | 30 | 433 |

- **Mock Interview AI-Turn Averages (Q2–Q6)**: **23.6 words/turn** (< 40 target), **27.4 eval tokens/turn** (< 80 target), `0` brackets/placeholders, `0` emojis, `1` question mark per turn.
- **TTS Cleaning Example (Q3)**: UI `"That's interesting - how did you handle potential data consistency between the GetX state and SQLite..."` -> TTS `"That's interesting, how did you handle potential data consistency between the Get X state and SQLite..."`.
- **Single-Call End-of-Session JSON Evaluation**: Succeeded in `1` call on `gemma3:1b` (`overall_score: 75`, `overall_grade: Good`, `280` eval tokens), returning 5 core scores mapped into all 10 UI metrics plus strengths, improvements, `improved_sample_answer`, and `next_steps`.

### B) English Conversation — 10-Turn Session Across All 5 Personalities & All 3 Difficulty Levels (`Topic: Travel`)

| Turn | Personality / Difficulty | Learner Input | Sanitized AI Response | Words | Eval Tokens | Prompt Tokens |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Friendly / Beginner | Last month I go to Jaipur with my family for weekend trip. | That's wonderful! Jaipur sounds fun. Do you want to share a little about what you did there? | 17 | 23 | 206 |
| 2 | Friendly / Intermediate | We visited Amer Fort in morning and saw amazing architecture. | Wow, that's a really impressive sight! Did you get to explore any other parts of the city? | 17 | 24 | 246 |
| 3 | Professional / Advanced | The street food was a little spicy for me what dishes should I try next time? | There are plenty of milder options - perhaps some delicious chaat or vegetable curries? | 14 | 20 | 297 |
| 4 | Professional / Beginner | Yes, I really enjoyed trying fresh ghewar and local sweets. | That's great to hear! Would you like to try some more sweets? | 12 | 18 | 323 |
| 5 | Teacher / Intermediate | Next winter I want to travel to Himachal Pradesh for trekking and mountain views. | That sounds like a fantastic adventure! Do you have any particular regions of Himachal you're thinking of? | 17 | 22 | 346 |
| 6 | Teacher / Advanced | Usually I prefer taking trains because I can read a book and relax. | Okay, that's a really good point. Trains offer a different perspective, aren't they? What kind of books do you enjoy reading? | 21 | 31 | 372 |
| 7 | Casual / Beginner | Packing light helps me move quickly between stations. | Wow, that's smart! Do you have any specific items you always take with you? | 14 | 20 | 390 |
| 8 | Casual / Intermediate | Once my train got delayed by three hours, so I talked with other travelers. | That's a bummer! Do you think it affected your plans at all? | 12 | 19 | 393 |
| 9 | Motivational / Advanced | Learning simple greeting words in the local language makes people smile. | That's a fantastic idea! Do you think you'd like to learn a few greetings from the region you're traveling to? | 20 | 29 | 388 |
| 10 | Motivational / Intermediate | Thanks, I feel much more fluent talking about travel experiences now. | That's awesome! Glad to hear it's helping you feel more confident. What's the most interesting thing you've seen so far? | 20 | 32 | 383 |

- **English Conversation Averages (Turns 1–10)**: **16.4 words/turn** (< 40 target), **23.8 eval tokens/turn** (< 80 target), `0` placeholders, `0` emojis, `0` markdown artifacts.
- **Sanitizer Normalization Observed Live**: On Turn 3 raw model output started with `"Absolutely! There are plenty of milder options – perhaps..."`; `TextSanitizer` stripped `"Absolutely! "` and normalized `–` to `-`, and `TtsTextCleaner` paused cleanly with `,`.

### C) Live NDJSON Streaming Check (`gemma3:1b`)

- Input: `"I prefer taking morning trains when the weather is cool."`
- Sentence 1 emitted immediately mid-stream (`streamed`): `["That's a good starting point."]`
- Trailing sentence on stream close (`finalSentences`): `["Could you elaborate on the specific kind of cool weather you prefer?"]`
- Combined UI/DB & TTS text matched identically: `"That's a good starting point. Could you elaborate on the specific kind of cool weather you prefer?"`

---

## 4. Unit & Controller Suite Coverage Added

- `test/text_sanitizer_and_tts_cleaner_test.dart`: Screenshot regression payload, heavy emojis (ZWJ/flags/skin tones), markdown syntax/links/tables, nested brackets & stage parentheticals, mixed Hindi Devanagari + English text, already-clean text preservation, `> 3` sentence truncation keeping `'?'`, `StreamingTextSanitizer` buffering & sentence consistency, `TtsTextCleaner` symbol expansion/URL removal, and `WhisperSttService.cleanAndValidateTranscript` hallucination filtering.
- `test/prompt_templates_and_ai_behavior_test.dart`: Full `InterviewType x DifficultyLevel` matrix (`<= 150` estimated tokens, zero `{`/`}`/`[`/`]`), all English Conversation options (`AiPersonality`, `LanguageDialect`, `CorrectionMode`, `ConversationStyle`, `AiResponseStyle`, `DifficultyLevel`), `isSmallLocalModel` (`<= 3B` vs larger) + `< 60` token example budget, stage progression, rolling summary, local repeat simplification, HTTP `Dio` verification for Ollama options (`keep_alive`, `num_ctx`, `num_predict`, `stop`), placeholder silent single retry, OpenRouter `:free` 429 fallback chain, NDJSON streaming, immediate termination on OpenRouter `data: [DONE]` & Ollama `done: true` even on open keep-alive streams, and single-call JSON evaluation parsing.
- `test/live_conversation_streaming_ui_test.dart`: Verifies `InterviewTranscriptPanel` shows only one thinking bubble (`Thinking of a response...` in English Conversation mode) before AI text arrives, never renders a second `DuTalk AI` thinking bubble beneath an active streaming `DuTalk AI` reply bubble, keeps `InterviewMainPanel` synced (`AI is responding...`, mic blocked while `isAiGenerating == true`), and restores `"Microphone ready — Tap to speak"` / `"Type your answer..."` cleanly as soon as generation completes.
- `test/session_controller_voice_flow_test.dart`: Config-driven opening greeting, streamed response sanitization + sentence-by-sentence TTS queue, silent retry on unresolved placeholder, local `"repeat"` / `"say that again"` / `"I did not understand"` handling without AI calls, quiet discard to mic ready on silent/empty/hallucinated STT (`0` bubbles, `0` AI calls, `0` TTS), 9s silence auto-stop transient hint, and strict mic/TTS mutual exclusion + post-TTS auto-enable.
- `test/vad_and_transcript_validator_test.dart`: Gate 1 synthetic PCM16 tests (zeros, low/fan-level white noise, 200ms rejected tone burst, 1.5s trimmed WAV tone burst, live chunked noise-floor calibration, Low vs High sensitivity presets), Gate 2 `TranscriptValidator` tests (`"Thank you."` rejected on silent/weak audio and accepted on strong clear speech or within full sentences, punctuation/blank/hallucination tag rejections, repetition loops, Whisper confidence thresholds, Latin script enforcement in English mode), `10x` repeated silent/noisy recording trials through `WhisperSttService` + `InterviewSessionController`, `< 300ms` rapid tap cancel, rapid toggling, and Gate 3 duplicate debounce.

---

## 5. Silent-Mic & Real Whisper FFI Verification (`whisper_ggml.dll` + `ggml-base.en.bin`)

### A) Root-Cause Reproduction & Clean Engine Comparison

- **Old Whisper FFI payload** (`initial_prompt: "Hello, technical interview..."`, `no_context: false`) on 3-second low-noise (`RMS ~0.002`) 16 kHz mono WAV:
  `{"@type":"transcribe","text":" Thank you."}` -> reproduced exact phantom bug.
- **Hardened Whisper FFI payload** (no conversational `initial_prompt`, `no_context: true`, `max_context: 0`, `suppress_non_speech_tokens: true`, `is_no_timestamps: false`):
  `{"@type":"transcribe","segments":[],"text":""}`.

### B) 10 Silent & Noisy Mic Trials + Real Windows SAPI Speech Check (Native FFI + Gate 1/Gate 2)

| Scenario | Audio Input (16 kHz Mono PCM16) | Gate 1 Result | Whisper FFI Output | Final Pipeline Outcome |
| --- | --- | --- | --- | --- |
| Silent Trials 1–5 (quiet room noise) | 3.0s noise (`amp=0.003`, calibrated floor `0.0017`, thold `0.0120`, peak `0.0018–0.0019`) | Rejected (`below_peak_threshold`, `voiced=0ms`) | *(Not called)* | **0 messages / 0 phantom transcripts** |
| Silent Trials 6–10 (fan-level ambient noise) | 3.0s noise (`amp=0.015`, calibrated floor `0.0085–0.0086`, thold `0.0213–0.0215`, peak `0.0092–0.0095`) | Rejected (`below_peak_threshold`, `voiced=0ms`) | *(Not called)* | **0 messages / 0 phantom transcripts** |
| Controller + `WhisperSttService` 10x Silences | 10 alternating zero / `amp=0.005` 600ms streams | Rejected `10/10` (`voiced=0ms`) | *(Not called)* | **`0` user messages, `0` AI calls, `0` TTS, state `idle`** |
| Real Spoken `"Thank you."` (Windows SAPI + 500ms pad) | 40,560 raw samples -> trimmed to **13,440 samples** (`voiced=460ms`, `avgSpeechRms=0.0989`, `peak=0.2320`) | Accepted & trimmed | `" Thank you."` | **Accepted (`"Thank you."`)** |
| Real Spoken Long Answer (Windows SAPI) | 108,800 raw samples -> trimmed to **97,600 samples** (`voiced=4780ms`, `avgSpeechRms=0.1071`) | Accepted & trimmed | `" I have three years of experience building scalable Flutter applications with SQLite and GitX."` | **Accepted** |

> **Scope Note**: Automated verification exercised the real Windows native `whisper_ggml.dll` (`ggml-base.en.bin`) FFI engine with synthetic quiet/fan-noise WAVs and Windows `System.Speech` synthesized 16 kHz mono speech WAVs alongside mocked `AudioRecorder` streams in `flutter test`; interactive in-room speaking tests using a human voice on the Windows GUI (`Microphone Array (Realtek(R) Audio)`) can be run on the rebuilt `build\windows\x64\runner\Release\du_talk_app.exe` binary.
