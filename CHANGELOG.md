# Changelog

## Live Conversation Streaming UI & Stream-Termination Fix

Fixed the live conversation UI contradiction seen during multi-sentence streaming (`InterviewTranscriptPanel`, `InterviewMainPanel`, `InterviewSessionView`, `InterviewSessionController`, `AiService`):

1. **Root Cause**:
   - During streamed replies (`InterviewSessionController.submitUserMessage`), `upsertAiTranscript` inserted/updated the `DuTalk AI` reply bubble and started TTS as soon as the first completed sentence arrived, while `isAiGenerating.value` remained `true` until the HTTP stream closed.
   - `InterviewTranscriptPanel` rendered `_AiThinkingBubble` (`"Thinking of next question..."`) whenever `widget.isGenerating` was `true` without checking whether the current turn's `DuTalk AI` bubble already existed in `_messages`, creating two stacked `DuTalk AI` bubbles (partial spoken response + spinner `"Thinking of next question..."` directly underneath it).
   - Meanwhile, `InterviewMainPanel` did not receive `isGenerating` (`controller.isAiGenerating.value`) or mode state, so the center status pill displayed `"Microphone ready — Tap to speak"` and left the mic enabled even while the AI was still streaming/formulating and the right-hand input bar showed `"AI is formulating next question..."`.
   - `_parseNdjsonOrSseStream` in `AiService` also used `continue` on OpenRouter `data: [DONE]` and did not exit immediately on Ollama `done: true`, leaving `isAiGenerating` active until socket EOF/idle timeout.

2. **Fixes Applied**:
   - **Transcript Panel (`lib/app/modules/interview_session/widgets/interview_transcript_panel.dart`)**: Suppressed `_AiThinkingBubble` once `_messages.isNotEmpty && _messages.last.isAi` during generation (`hasStreamingAiBubble`), moved the live generation indicator inline into that single active AI bubble header (`Typing...` / `Formulating...`), added mode-aware English Conversation labels (`"Thinking of a response..."`, `"AI is formulating a response..."`), guarded Enter submission while blocked, and auto-scrolled on in-place last-message text updates.
   - **Main Panel & Session View (`lib/app/modules/interview_session/widgets/interview_main_panel.dart`, `lib/app/modules/interview_session/views/interview_session_view.dart`)**: Passed `isGenerating` and `isConversationMode` from `InterviewSessionView` into both compact and desktop panel layouts, updated the center status pill (`"AI is responding..."` / `"AI is formulating next question..."`), disabled mic start while generating, avoided redundant card crossfades per sentence update (`const ValueKey<String>('question_text_content')`), and updated the instruction prompt consistently.
   - **Controller & Stream Parser (`lib/app/modules/interview_session/controllers/interview_session_controller.dart`, `lib/app/services/ai_service.dart`)**: Guarded `toggleListening` and `startListening` against starting mic capture while `isAiGenerating.value` is `true`; updated `_parseNdjsonOrSseStream` to return immediately on SSE `data: [DONE]` and Ollama `done: true`, propagate mid-stream JSON errors as `AiException`, and decode UTF-8 with `allowMalformed: true`.

## Root Cause Analysis & 3-Gate Fix: Phantom Transcripts ("Thank you.") on Silent Mic Recording

Investigation of `lib/app/services/whisper_stt_service.dart`, `lib/app/modules/interview_session/controllers/interview_session_controller.dart`, and the native `whisper_ggml` (`whisper.cpp` on Windows via `whisper_ggml.dll` FFI) pipeline identified why toggling the mic ON and OFF without speaking produced `"Thank you."` and triggered an AI reply:

1. **STT Engine & Audio Capture**:
   - DuTalk uses offline `whisper.cpp` via `whisper_ggml ^2.10.0` (`ggml-base.en.bin` / `ggml-small.en.bin`), invoked on Windows through `whisper_ggml.dll`'s `getTextFromWavFile` FFI request and on other targets via `WhisperController.transcribe(...)`.
   - Audio is captured using `record ^7.1.2` (`AudioRecorder`) at `16000 Hz`, `mono` (`1` channel), `16-bit PCM` (`record_windows` Media Foundation capture).

2. **Root Causes Observed**:
   - **No Voice Activity Detection (Gate 1 missing)**: `WhisperSttService.stopAndTranscribe()` only checked `recordedFile.length() < 1024` (~32 ms of PCM), sending any silent or ambient-noise recording directly to Whisper without checking speech energy or voiced duration, and without trimming leading/trailing silence.
   - **Whisper Context & Prompt Hallucination Bias**: `stopAndTranscribe()` passed `initial_prompt: "Hello, technical interview and English conversation practice. Please transcribe clearly in English."` with `no_context: false` and no `max_context: 0` (`condition_on_previous_text`). Reproducing directly against `whisper_ggml.dll` + `ggml-base.en.bin` with a 3-second low-noise (`RMS ~0.002`) 16 kHz mono WAV returned `{"@type":"transcribe","text":" Thank you."}` under the old parameters versus `{"@type":"transcribe","segments":[],"text":""}` when `initial_prompt` was removed and `no_context: true`, `max_context: 0` were set.
   - **No Hallucination Filter (Gate 2 missing) & Unclear-Speech Fallback Loop**: `cleanAndValidateTranscript` only removed `[BLANK_AUDIO]` / `(silence)` tags and checked for any alphanumeric character, allowing phantom phrases (`"Thank you."`, `"Thanks"`, `"you"`, `"."`) into `sendUserMessage()`, while non-awaited `stopSpeech()` allowed residual TTS audio to overlap mic start.

3. **Implemented 3-Gate Fix**:
   - **Constants (`lib/app/core/constants/stt_constants.dart`)**: Centralized VAD timing/energy defaults and extensible phantom phrase/tag blocklists (`weakAudioHallucinationPhrases`, `alwaysBlockedSoleSttTokens`, `hallucinationAttributionPatterns`, `nonSpeechBracketTagRegex`).
   - **Gate 1 — VAD & Trimming (`lib/app/core/utils/audio_vad_analyzer.dart`, `lib/app/services/whisper_stt_service.dart`)**: Switched `WhisperSttService` to real-time 16 kHz mono PCM16 streaming capture (`AudioEncoder.pcm16bits` with echo cancellation/noise suppression/auto-gain enabled and WAV fallback), 400 ms ambient noise-floor calibration, sensitivity thresholds mapped from Settings' `Voice Recognition` (`Low` / `High`), minimum 350 ms voiced-duration check, leading/trailing silence trimming (`180 ms` pad) before writing WAV, <300 ms accidental-tap cancel, 9-second continuous-silence auto-stop with transient hint, and Whisper anti-hallucination parameters (`no_context: true`, `max_context: 0`, `suppress_non_speech_tokens: true`, no conversational `initial_prompt`).
   - **Gate 2 — Transcript Validation (`lib/app/core/utils/transcript_validator.dart`)**: Rejects empty/symbol-only text, `<2` char fragments, non-Latin hallucinations when English is expected, repetitive word loops, unreliable Whisper probabilities (`no_speech_prob > 0.6`, `avg_logprob < -1.0`), and isolated phantom phrases when audio was weak/short — while preserving `"Thank you"` in full sentences or clearly spoken high-energy bursts.
   - **Gate 3 — Controller Guards (`lib/app/modules/interview_session/controllers/interview_session_controller.dart`, `lib/app/services/tts_service.dart`)**: Unified submission through `submitUserMessage`, added 3s duplicate debounce, ensured `isListening` & `isTranscribing` always reset cleanly to `"Microphone ready"`, awaited `TtsService.stop()` + 300 ms settle delay (fixing a `TtsService._speechRequestEpoch` stop/speak race), cancelled in-flight STT on restart or session exit, and returned quietly on rejected/silent mic stops.

## Post-Edit Summary: Conversational AI, Sanitization, Token Optimization & Voice-First Flow (Steps 2-8)

All UI layouts, widgets (`InterviewMainPanel`, `InterviewTranscriptPanel`), and colors remain unchanged. All behavioral fixes live in the service, prompt, sanitization, and session controller layers:

1. **Centralized Role-Based Prompts (`lib/app/services/prompt_templates.dart`)**
   - Consolidated all prompts into `PromptTemplates` with strict base token budgets (`<= 150` estimated tokens each).
   - **Mock Interview**: Injects real `targetCompany` (falling back cleanly to `'our company'` when empty), `targetJobRole`, `selectedEducation`, `selectedInterviewType`, `selectedTechnicalSkills`, `selectedSoftSkills`, `mockDifficulty`, and candidate profile name (omitting unset or default `'Student User'`). Controlled stage progression via `computeInterviewFlowState` (`greeting/intro -> warmUp -> coreQuestion -> followUp -> closing`) with question counters and difficulty/interview-type focus rules.
   - **English Conversation**: Maps `DifficultyLevel`, `AiPersonality`, `LanguageDialect`, `CorrectionMode`, `ConversationStyle`, and `AiResponseStyle` to one concise sentence each.
   - Added config-built `buildInitialGreetingMessage(...)` (no LLM network round-trip on session start), local repeat detection/simplification (`isRepeatRequest`, `buildSimplifiedRepeatReply`), empty-STT canned voice prompts (`emptySttCannedReplies`), small local model (`<= 3B`) few-shot example injection (`< 60` tokens), and single-call compact JSON evaluation prompt builder (`buildEvaluationPrompts`).

2. **Token Optimization (`lib/app/services/ai_service.dart`, `lib/app/services/transcript_evaluator.dart`)**
   - Conversation turns cap output at `conversationMaxTokens = 75` (`num_predict` for Ollama, `max_tokens` for OpenRouter), `conversationTemperature = 0.65`, stop sequences `['Candidate:', 'User:', 'Learner:', '\n\n']`, Ollama `keep_alive: '10m'`, and `num_ctx: 2048`.
   - `buildConversationMessages` replaces older history with a local rule-based summary (`summarizeOlderTurnsLocally`) plus only the last 6 recent turns + current user input.
   - End-of-session evaluation computes WPM, filler counts, answer lengths, and weakest answer deterministically via `TranscriptEvaluator.computeSpeakingMetrics(...)` and runs a single JSON call (`temperature: 0.2`, `evaluationMaxTokens = 650`) returning overall score, 5 core ratings, 3 strengths, 3 improvements, an improved sample rewrite, and next steps.

3. **Output & Speech Sanitization (`lib/app/core/utils/text_sanitizer.dart`, `lib/app/core/utils/tts_text_cleaner.dart`)**
   - Added `TextSanitizer` and incremental `StreamingTextSanitizer` (holding partial markdown/brackets/`<think>`) applied before UI rendering, before SQLite persistence (`_buildSanitizedTranscriptsForPersistence`), and before TTS, plus `TextSanitizer.sanitizeUserInput` for candidate inputs.
   - Strips emojis/pictographs/ZWJ/flags/variation selectors/skin-tone modifiers, markdown syntax, stage directions/parentheticals, nested `[...]`/`{...}`/`<...>`, filler openers (`"Okay, here we go!"`, `"Sure!"`, etc.), wrapping quotes, and unsupported characters while preserving letters/combining marks (including Devanagari) and normal punctuation. Triggers one silent retry when unresolved placeholders (`[..]`, `{{..}}`) appear, and truncates replies exceeding 3 sentences while retaining any `'?'` question sentence.
   - Added `TtsTextCleaner` (invoked by `TtsSpeechPreprocessor.prepareForSpeech` right before synthesis) to remove URLs/emojis/symbols and expand spoken symbols (`&` -> `and`, `%` -> `percent`, `/` -> `out of` or `or`, `C++` -> `C plus plus`, acronyms).

4. **Streaming Voice-First Pipeline & Provider Hardening (`lib/app/services/tts_service.dart`, `lib/app/services/whisper_stt_service.dart`, `lib/app/modules/interview_session/`)**
   - Added NDJSON/SSE streaming (`AiService.streamSessionReply`) driving sentence-by-sentence TTS (`TtsService.beginTurnSpeech`, `enqueueSentence`, `endTurnSpeech`) and incremental center-card display (`InterviewSessionView` clears loading shimmer as soon as sentence 1 streams in).
   - Enforced synchronous mic/TTS mutual exclusion (`onBeforeSpeak` invoked before `stop()`) and automatic mic re-enable after AI speech (`onTurnSpeechCompleted`) when the Whisper STT model is ready and the user is not typing.
   - `WhisperSttService.cleanAndValidateTranscript` filters empty/hallucinated Whisper tags (`[BLANK_AUDIO]`, `(silence)`, `(inaudible)`, `<|...|>`), and `InterviewSessionController` plays a short canned voice prompt instead of calling AI on unclear STT; repeat requests (`"repeat"`, `"say again"`, `"I did not understand"`) resolve locally without calling AI.
   - Added OpenRouter `:free` fallback rotation on `429`/transient errors (`google/gemma-4-26b-a4b-it:free -> google/gemma-4-31b-it:free -> meta-llama/llama-3.3-70b-instruct:free -> meta-llama/llama-3.1-8b-instruct:free`).

## Pre-Edit Audit: Current AI, UI, and TTS Flow (Step 1)

Before refactoring, the end-to-end flow across DuTalk's Mock Interview and English Conversation modes works as follows:

1. **Prompt Construction (`lib/app/services/ai_service.dart`)**
   - Prompts are currently embedded inline inside `AiService.generateInitialQuestion(...)`, `AiService.generateSessionReply(...)`, `AiService.generateSessionEvaluation(...)`, and `AiService.testModelInference(...)` instead of a dedicated `prompt_templates.dart`.
   - `generateInitialQuestion(...)` calls the LLM over the network to produce an opening greeting + first question (`maxTokens: 150`), which frequently triggers robotic openers (`"Okay, here we go!"`), markdown stage directions (`**(Warmly and professionally)**`), emojis, and unresolved placeholders (`[Candidate Name]`).
   - `generateSessionReply(...)` reads `SessionController` fields (`targetJobRole`, `mockDifficulty`, `selectedInterviewType`, `selectedTechnicalSkills`, `targetCompanyController`, `selectedTopic`, `selectedPersonality`, `selectedConversationStyle`, `selectedDialect`) but omits user profile name, `selectedEducation`, `selectedSoftSkills`, `selectedCorrectionMode`, `selectedResponseStyle`, interview stage progression, and `englishDifficulty`. It sends up to 8 raw history messages without rolling summarization, uses `maxTokens: 300`, and omits `num_ctx`, `keep_alive`, and stop sequences.
   - `generateSessionEvaluation(...)` sends the full transcript without code-computed speaking metrics (WPM, filler counts, answer lengths) and requests `maxTokens: 1500` for a 10-element JSON metrics array.

2. **AI Response Reception (`lib/app/services/ai_service.dart`)**
   - Chat inference (`sendChatMessage`, `_sendOllamaChat`, `_sendOpenRouterChat`) is strictly **non-streaming** (`stream: false`); only `pullOllamaModel` uses `ResponseType.stream`.
   - `_cleanResponseText(...)` only strips `<think>...</think>` blocks and trims whitespace. Emojis, markdown formatting, stage directions, bracketed placeholders, multi-question walls of text, and filler openers pass straight through.
   - `_sendOpenRouterChat(...)` retries the single configured model on 429/502/503/504 without falling back across free OpenRouter models.

3. **UI Display (`lib/app/modules/interview_session/`)**
   - `InterviewSessionController` stores the AI reply in `currentQuestionText.value` and appends a `TranscriptMessage` to `transcriptMessages` (persisted to SQLite `transcript_messages` via `AppDatabaseService.saveCompleteSession` / `TranscriptMessageDao` at `endSession()`).
   - **Center card**: `InterviewSessionView` binds `controller.currentQuestionText.value` (with `latestAiQuestion` fallback) and `isLoadingQuestion` to `InterviewMainPanel._buildQuestionCard`, which displays `Text(widget.questionText)` or `_QuestionCardShimmer`.
   - **Right-side chat panel**: `InterviewSessionView` passes `controller.transcriptMessages` to `InterviewTranscriptPanel`, which renders `_TranscriptBubble` items (with a per-bubble speaker button) and `_AiThinkingBubble`.

4. **TTS & Voice Interaction (`lib/app/services/tts_service.dart`, `lib/app/services/whisper_stt_service.dart`, `lib/app/modules/interview_session/controllers/interview_session_controller.dart`)**
   - `InterviewSessionController.playAiResponse(...)` calls `TtsService.to.speak(text, utteranceId: utteranceId)` once the full non-streamed reply finishes.
   - `TtsService.speak(...)` cancels previous playback (`stop()`) and runs `TtsSpeechPreprocessor.prepareForSpeech(...)`, which strips basic markdown and expands select acronyms/numbers, but does **not** strip emojis/pictographs/variation selectors/ZWJ/stage directions/brackets — causing Windows TTS to read emoji names aloud.
   - There is no sentence-by-sentence TTS queue during streaming, no automatic mic re-enable after TTS completion, no local repeat/simplification handler for `"repeat"` / `"say again"` / `"I did not understand"`, and no spoken/canned prompt when STT returns empty or non-speech hallucinations (e.g. `[BLANK_AUDIO]`).
