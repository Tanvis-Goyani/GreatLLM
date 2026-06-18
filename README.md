# GreatLLM

A production-grade **Flutter LLM chat client** — a ChatGPT-style streaming assistant with
Supabase auth, offline-first caching, voice playback, and a minimalist monochrome design.

Built on **Clean Architecture** (data / domain / presentation) with feature-first modules:
`flutter_bloc` for state, `get_it` + `injectable` for DI, and `go_router` for auth-aware navigation.

---

## Features

**Authentication**
- Email / password sign-up & sign-in with form validation
- Offline-first auto-login — a cached user signs in instantly; the remote session is revalidated only when online, so going offline never logs you out
- Sign-out wipes all local caches so a second account can't see stale data

**Chat & AI streaming**
- Real-time token streaming from an OpenAI-compatible endpoint (Groq `llama-3.3-70b-versatile`), parsed from raw SSE
- Markdown rendering of replies (code blocks, lists, blockquotes)
- Stop mid-stream — the partial reply is saved and flagged "Stopped"
- Background-safe streaming — switching conversations never kills an in-flight response; each keeps streaming, persists itself, and is restored on return
- Optimistic UI, auto-titling, multi-turn context, and message pagination

**Voice (text-to-speech)**
- Tap any reply to hear it spoken aloud — synthesized via the OpenAI `/audio/speech` API and streamed chunk-by-chunk through the SoLoud audio engine for low-latency playback
- Long replies are automatically split into sequential chunks and spoken back-to-back

**Conversations**
- Conversation list with relative timestamps and infinite-scroll pagination
- Empty chats hidden via a Supabase `INNER JOIN`
- Slide-out drawer for switching chats without leaving the screen

**Offline-first caching (Hive)**
- Instant first paint from a local cache, then background revalidation from Supabase
- Bounded rolling-window cache (newest 15 conversations / 40 messages per chat) with eviction
- Message prefetch so chats open instantly, even offline

**Theming & UX**
- Light / dark / system theme, one-tap cycle, persisted in Hive
- Centralized monochrome design system; branded splash on the first frame
- Animated polish — staggered entrances, typing-dots, shimmer skeletons, fade-through transitions
- Bundled fonts (Space Grotesk / Inter / JetBrains Mono) for offline-safe rendering

---

## Architecture

```
lib/
├── app/        # Bootstrap, root App widget, router, splash
├── core/       # error, theme, widgets, network, audio, constants, usecases
├── injection/  # get_it + injectable wiring
└── features/
    ├── auth/   # data / domain / presentation (BLoC)
    ├── chat/   # data / domain / presentation (BLoC)
    └── home/   # presentation
```

Each feature follows **domain ← data → presentation**: the domain layer defines entities,
repository interfaces, and use cases; the data layer implements them with remote (Supabase / HTTP)
and local (Hive) sources; the presentation layer holds BLoCs, pages, and widgets. Errors flow as
`Either<Failure, T>` (dartz) rather than thrown exceptions.

| Concern              | Packages                                                    |
| -------------------- | ----------------------------------------------------------- |
| State management     | `flutter_bloc`, `equatable`, `freezed`                      |
| Dependency injection | `get_it`, `injectable`                                       |
| Routing              | `go_router`                                                  |
| Backend / Auth       | `supabase_flutter`                                           |
| Local storage        | `hive_ce`, `hive_ce_flutter`                                 |
| Networking           | `http` (raw SSE streaming)                                   |
| Audio                | `flutter_soloud` (streaming PCM playback)                   |
| Functional errors    | `dartz`                                                      |
| UI                   | `flutter_markdown`, `shimmer`, `infinite_scroll_pagination` |

---

## Getting started

### Prerequisites
- Flutter SDK `^3.12.0`
- A Supabase project (URL + anon key)
- A Groq API key (chat) and, optionally, an OpenAI API key (voice)

### Configuration
Create a `.env` file in the project root:

```env
SUPABASE_URL=your-supabase-url
SUPABASE_ANON_KEY=your-supabase-anon-key
OPENAI_API_KEY=your-groq-api-key   # chat (Groq, OpenAI-compatible)
TTS_API_KEY=your-openai-api-key    # voice (optional)
```

Endpoints and models are configured in [app_constants.dart](lib/core/constants/app_constants.dart).

### Run
```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # freezed / injectable / hive / json
flutter run
```

### Supabase schema
Two tables are expected:
- `conversations` — `id, user_id, title, created_at, updated_at`
- `messages` — `id, conversation_id, role, content, is_partial, created_at`

Column names are centralized in [supabase_constants.dart](lib/core/constants/supabase_constants.dart).

---

## Notes

- **API keys are read client-side** from a bundled `.env`. For a public release, proxy LLM/TTS
  calls through a backend (e.g. a Supabase Edge Function) so keys aren't extractable from the build.
- **Signup with email confirmation** — if your Supabase project requires confirmation, `signUp`
  returns a user without a session; the app routes to Login on the next online launch until confirmed.

## Project layout (key files)

| Area                            | File                                                                                       |
| ------------------------------- | ------------------------------------------------------------------------------------------ |
| App entry / bootstrap           | [main.dart](lib/main.dart), [bootstrap.dart](lib/app/bootstrap.dart)                       |
| Routing                         | [app_router.dart](lib/app/router/app_router.dart)                                          |
| Chat BLoC (streaming)           | [chat_bloc.dart](lib/features/chat/presentation/bloc/chat_bloc.dart)                       |
| Voice (TTS) cubit               | [speech_cubit.dart](lib/features/chat/presentation/bloc/speech_cubit.dart)                 |
| LLM SSE client                  | [openai_data_sources.dart](lib/features/chat/data/datasources/openai_data_sources.dart)    |
| Chat repository (offline-first) | [chat_repository_impl.dart](lib/features/chat/data/repositories/chat_repository_impl.dart) |
| Design system                   | [core/theme/](lib/core/theme/), [core/widgets/](lib/core/widgets/)                         |
