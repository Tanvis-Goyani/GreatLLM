---
name: flutter-ai-chat-app
description: >
  Master skill for building and maintaining a production-grade Flutter AI Chat
  application (ChatGPT/Claude-style) with BLoC + Clean Architecture. Use this
  skill for ANY task in this project — adding features, fixing bugs, writing
  tests, refactoring, or onboarding new screens. Always consult this skill
  before writing any Flutter code in this project. It defines the non-negotiable
  architecture rules, folder structure, naming conventions, state management
  patterns, streaming logic, pagination strategy, and Supabase/Hive data layer
  contracts. Violating these rules breaks the entire architecture — so read this
  skill completely before touching any file.
---

# Flutter AI Chat App — Master Skill

## What Is This App

A production-quality Flutter AI Chat application. The experience is identical to
Claude or ChatGPT — real-time streaming responses, full conversation history,
authentication, offline support, and pagination everywhere. Every architectural
decision here is deliberate, scalable, and testable.

---

## Tech Stack

| Layer            | Technology                      | Why                                            |
| ---------------- | ------------------------------- | ---------------------------------------------- |
| State Management | `flutter_bloc` + `equatable`    | Predictable, testable, scalable                |
| DI               | `get_it` + `injectable`         | Compile-safe, no service locator anti-patterns |
| Remote DB        | Supabase                        | Auth + realtime-ready Postgres                 |
| Local Cache      | Hive                            | Fast, typed, offline-first                     |
| LLM              | OpenAI API (SSE streaming)      | Token-by-token streaming via `http`            |
| Navigation       | `go_router`                     | Deep links, guards, declarative                |
| Code Gen         | `freezed` + `json_serializable` | Immutable models, union states                 |
| Pagination       | `infinite_scroll_pagination`    | Drawer list + in-chat history                  |
| Markdown         | `flutter_markdown`              | Render AI responses properly                   |

---

## Non-Negotiable Architecture Rules

### Rule 1: Feature-First Folder Structure

```
lib/
├── core/
│   ├── constants/
│   │   ├── app_constants.dart          # Endpoints, page sizes, timeouts
│   │   └── hive_constants.dart         # Box names, Hive type IDs
│   ├── error/
│   │   ├── exceptions.dart             # ServerException, CacheException, AuthException, StreamException
│   │   └── failures.dart               # ServerFailure, CacheFailure, AuthFailure, StreamFailure, NetworkFailure
│   ├── network/
│   │   └── network_info.dart           # Connectivity checker (connectivity_plus)
│   ├── theme/
│   │   ├── app_colors.dart             # All color constants
│   │   ├── app_theme.dart              # ThemeData dark + light
│   │   └── app_typography.dart         # TextStyle constants
│   ├── usecases/
│   │   └── usecase.dart                # Abstract UseCase<T,P> + StreamUseCase<T,P> + NoParams
│   └── utils/
│       ├── date_formatter.dart
│       └── extensions.dart             # String, DateTime, BuildContext extensions
│
├── features/
│   ├── auth/
│   │   ├── data/
│   │   │   ├── datasources/
│   │   │   │   └── auth_data_sources.dart     # Remote (Supabase) + Local (Hive) in one file
│   │   │   ├── models/
│   │   │   │   └── user_model.dart            # Hive + JSON, extends nothing, converts to/from entity
│   │   │   └── repositories/
│   │   │       └── auth_repository_impl.dart  # implements AuthRepository
│   │   ├── domain/
│   │   │   ├── entities/
│   │   │   │   └── user_entity.dart           # Pure Dart — zero package dependencies
│   │   │   ├── repositories/
│   │   │   │   └── auth_repository.dart       # Abstract interface only
│   │   │   └── usecases/
│   │   │       └── auth_usecases.dart         # SignIn, SignUp, SignOut, GetCachedUser
│   │   └── presentation/
│   │       ├── bloc/
│   │       │   ├── auth_bloc.dart
│   │       │   ├── auth_event.dart
│   │       │   └── auth_state.dart
│   │       ├── pages/
│   │       │   ├── login_page.dart
│   │       │   └── signup_page.dart
│   │       └── widgets/
│   │           └── auth_widgets.dart          # AuthTextField, AuthButton (shared)
│   │
│   ├── home/
│   │   └── presentation/
│   │       └── pages/
│   │           └── home_page.dart             # No data/domain needed — uses chat BLoC
│   │
│   └── chat/
│       ├── data/
│       │   ├── datasources/
│       │   │   ├── openai_data_source.dart    # SSE streaming via http.Client
│       │   │   └── chat_data_sources.dart     # Remote (Supabase) + Local (Hive)
│       │   ├── models/
│       │   │   ├── conversation_model.dart    # Hive + JSON
│       │   │   └── message_model.dart         # Hive + JSON
│       │   └── repositories/
│       │       └── chat_repository_impl.dart  # Remote-first, Hive fallback
│       ├── domain/
│       │   ├── entities/
│       │   │   └── chat_entities.dart         # ConversationEntity + MessageEntity + MessageRole
│       │   ├── repositories/
│       │   │   └── chat_repository.dart       # Abstract interface
│       │   └── usecases/
│       │       └── chat_usecases.dart         # SendMessage, SavePartial, GetConversations, GetMessages, CreateConversation
│       └── presentation/
│           ├── bloc/
│           │   ├── chat_bloc.dart             # Main chat + streaming logic
│           │   ├── chat_event.dart            # Sealed events
│           │   ├── chat_state.dart            # Freezed state
│           │   ├── conversation_list_bloc.dart
│           │   └── conversation_list_event_state.dart
│           ├── pages/
│           │   └── chat_page.dart
│           └── widgets/
│               └── chat_widgets.dart          # MessageBubble, StreamingText, InputBar, Drawer, all in one
│
├── injection/
│   ├── injection.dart                         # GetIt entry point
│   └── injection.config.dart                  # Generated — never edit manually
│
├── app/
│   ├── app.dart                               # MultiBlocProvider + MaterialApp.router
│   └── router/
│       ├── app_router.dart                    # GoRouter + redirect guard
│       └── app_routes.dart                    # Route path constants
│
└── main.dart                                  # Bootstrap: Hive + GetIt + Supabase + dotenv
```

---

### Rule 2: Layer Dependency Direction

```
Presentation  →  Domain  ←  Data
```

- **Domain** has zero Flutter, Supabase, Hive, or any external package dependency. Pure Dart only.
- **Data** depends on Domain interfaces. Implements them. Never the other way.
- **Presentation** imports only Domain use cases. Never imports data layer directly.
- **Core** is shared across all layers. Has no feature dependencies.

If you find yourself importing a model inside a BLoC — stop. That is an architecture violation.

---

### Rule 3: Repository Pattern — Cache-First, Revalidate (stale-while-revalidate)

**Supabase is the permanent source of truth; Hive is a bounded, rolling cache for instant first paint + offline.** Every write is write-through (Supabase AND Hive). Reads are cache-first:

1. **First paint (page 0):** read Hive and show it immediately — **no loading spinner**.
2. **Revalidate:** in the background, fetch page 0 from Supabase, replace the painted items, and refresh the Hive window.
3. **Pagination (page 1+):** fetch from Supabase (older than the cached window); fall back to Hive only when offline.

The repository exposes BOTH a cache-only read and a revalidating read:

```dart
// Cache-only — instant, never errors on empty (returns []).
Future<Either<Failure, List<T>>> getCachedX({required String id, required int limit}) async {
  try {
    final cached = await localDataSource.getCachedX(id: id, page: 0, limit: limit);
    return Right(cached.map((m) => m.toEntity()).toList());
  } on CacheException {
    return const Right([]);                      // empty cache is not an error
  }
}

// Revalidating — network truth, write-through to Hive, offline fallback.
Future<Either<Failure, List<T>>> getX({required String id, required int page, required int limit}) async {
  try {
    final models = await remoteDataSource.getX(id: id, page: page, limit: limit);
    await localDataSource.cacheX(models);        // write-through + rolling-window trim
    return Right(models.map((m) => m.toEntity()).toList());
  } on ServerException catch (e) {
    try {
      final cached = await localDataSource.getCachedX(id: id, page: page, limit: limit);
      return Right(cached.map((m) => m.toEntity()).toList());
    } on CacheException {
      return Left(ServerFailure(e.message));
    }
  }
}
```

The **BLoC** orchestrates the two phases: emit cached → await network → emit fresh. No repository ever returns a raw model. Always `Either<Failure, Entity>`.

**Hive rolling-window sizes (the local cache only ever holds a recent slice):**

| Cache                       | Window                                               | Trim rule                                                          |
| --------------------------- | ---------------------------------------------------- | ------------------------------------------------------------------ |
| Conversations               | newest **15** (`AppConstants.conversationCacheSize`) | on write, evict oldest beyond 15 (by `updatedAt`)                  |
| Messages (per conversation) | newest **40** (`AppConstants.messageCacheSize`)      | on write, evict oldest beyond 40 per conversation (by `createdAt`) |

---

### Rule 4: BLoC Rules — No Exceptions

- Every event: **sealed class** (Dart 3 `sealed class`)
- Every state: **freezed** (`@freezed` annotation with `copyWith`)
- BLoC never imports a repository, model, or data source — **use cases only**
- Use `on<Event>((event, emit) async { })` syntax — never `mapEventToState`
- Navigation **never** happens inside BLoC — use `BlocListener` in the widget tree
- Never call `context.read` after an `await` — store the bloc reference before async gaps

```dart
// CORRECT
on<ChatSendMessageEvent>((event, emit) async {
  final bloc = this; // reference before async
  emit(state.copyWith(status: ChatStatus.loading));
  final result = await sendMessageUseCase(params);
  result.fold(
    (failure) => emit(state.copyWith(status: ChatStatus.error, errorMessage: failure.message)),
    (stream)  => /* subscribe */,
  );
});
```

---

### Rule 5: Streaming Contract — The Most Critical Feature

**Flow:**

1. User taps Send → `ChatSendMessageEvent` dispatched
2. BLoC saves user message via use case → calls `streamCompletion`
3. `openai_data_source.dart` opens SSE HTTP connection → returns `Stream<String>`
4. BLoC subscribes via `StreamSubscription` (held as **class field**, never in freezed state)
5. Every token → internal `_ChatStreamTokenEvent` → appended to `streamingBuffer` in state
6. Widget reads `streamingBuffer` and renders it live
7. **Pause:** user taps stop → `ChatStopGenerationEvent` → `subscription.cancel()` → save partial content via `SavePartialMessageUseCase` → add as `isPartial: true` message
8. **Complete:** stream done → `_ChatStreamDoneEvent` → save full content → add as `isPartial: false` message

```dart
// StreamSubscription MUST be a class field in ChatBloc — NOT inside freezed state
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  StreamSubscription<String>? _streamSubscription; // class field

  Future<void> _onStopGeneration(event, emit) async {
    await _streamSubscription?.cancel();
    _streamSubscription = null;
    // save state.streamingBuffer as partial message
  }
}
```

**Send/Pause button toggle:**

```dart
// In ChatInputBar widget
onPressed: isStreaming ? onStop : onSend
icon: isStreaming ? Icons.stop_rounded : Icons.arrow_upward_rounded
```

---

### Rule 6: Pagination — Two Contexts

**Conversations list (Drawer + Home):**

- `PagingController<int, ConversationEntity>` from `infinite_scroll_pagination`
- Page size: `AppConstants.conversationPageSize` (= 10)
- **Page 0 is cache-first** (Hive newest 15 → instant paint), then revalidated from Supabase. Pages 1+ from Supabase.
- Page 0 replaces the controller's first page via `pagingController.value = PagingState(...)`; pages 1+ use `appendPage`/`appendLastPage`.
- Order: `updated_at DESC` (most recently active first)
- Supabase: `.order('updated_at', ascending: false).range(offset, offset + limit - 1)`

**Messages inside a conversation:**

- Page size: `AppConstants.messagePageSize` (= 20)
- **Page 0 is cache-first** (Hive newest 40 → instant paint, shows newest 20), then revalidated from Supabase.
- `ScrollController` listener: load more when user scrolls to top
- Older messages **append** to the list (which, in a reversed `ListView`, places them at the top)
- Supabase: `.order('created_at', ascending: false).range(offset, offset + limit - 1)`

---

### Rule 7: Supabase Schema

```sql
-- Messages table
CREATE TABLE messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
  role TEXT NOT NULL CHECK (role IN ('user', 'assistant')),
  content TEXT NOT NULL,
  is_partial BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Conversations table
CREATE TABLE conversations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL DEFAULT 'New Chat',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Row Level Security
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE messages ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users own their conversations"
  ON conversations FOR ALL USING (auth.uid() = user_id);

CREATE POLICY "Users own their messages"
  ON messages FOR ALL USING (
    conversation_id IN (SELECT id FROM conversations WHERE user_id = auth.uid())
  );
```

---

### Rule 8: Hive Type IDs — Never Change After First Run

```
UserModel           → typeId = 0
ConversationModel   → typeId = 1
MessageModel        → typeId = 2
```

Changing a typeId after data exists corrupts local storage silently.

---

### Rule 9: Auth Flow + Auto-Login

- On app start: `AuthBloc` fires `AuthCheckStatusEvent` immediately (`lazy: false` in provider)
- `GetCachedUserUseCase` reads Hive — if user exists, emit `AuthState.authenticated`
- GoRouter redirect guard fires on every `AuthBloc` state change via `GoRouterRefreshStream`
- Supabase session is restored automatically on app restart if not signed out

---

### Rule 10: Naming Conventions

| Type                  | Convention                 | Example                             |
| --------------------- | -------------------------- | ----------------------------------- |
| Files                 | `snake_case.dart`          | `chat_bloc.dart`                    |
| Classes               | `PascalCase`               | `ChatBloc`                          |
| BLoC Events           | `FeatureVerbNounEvent`     | `ChatSendMessageEvent`              |
| BLoC States (freezed) | `FeatureState`             | `ChatState`                         |
| Use Cases             | `VerbNounUseCase`          | `SendMessageUseCase`                |
| Entities              | `NounEntity`               | `MessageEntity`                     |
| Models (data layer)   | `NounModel`                | `MessageModel`                      |
| Repository (abstract) | `NounRepository`           | `ChatRepository`                    |
| Repository (impl)     | `NounRepositoryImpl`       | `ChatRepositoryImpl`                |
| DataSource (abstract) | `NounRemoteDataSource`     | `ChatRemoteDataSource`              |
| DataSource (impl)     | `NounRemoteDataSourceImpl` | `ChatRemoteDataSourceImpl`          |
| Pages                 | `NounPage`                 | `ChatPage`                          |
| Widgets               | `NounWidget` / `NounTile`  | `MessageBubble`, `ConversationTile` |

---

### Rule 11: Error Handling — Every Layer Has a Role

| Layer       | Throws                                                                  | Returns                              |
| ----------- | ----------------------------------------------------------------------- | ------------------------------------ |
| Data Source | `ServerException`, `CacheException`, `AuthException`, `StreamException` | Raw model or throws                  |
| Repository  | Catches exceptions                                                      | `Either<Failure, Entity>`            |
| Use Case    | Nothing                                                                 | Passes `Either` through              |
| BLoC        | Nothing                                                                 | Emits error state                    |
| Widget      | Nothing                                                                 | `BlocListener` shows SnackBar/dialog |

Never let exceptions bubble above the repository layer.

---

## pubspec.yaml — Full Dependency List

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_bloc: ^8.1.6
  equatable: ^2.0.5
  get_it: ^7.7.0
  injectable: ^2.4.4
  dartz: ^0.10.1
  supabase_flutter: ^2.5.6
  http: ^1.2.1
  hive_flutter: ^1.1.0
  go_router: ^14.2.7
  freezed_annotation: ^2.4.1
  json_annotation: ^4.9.0
  infinite_scroll_pagination: ^4.0.0
  flutter_markdown: ^0.7.3
  shimmer: ^3.0.0
  google_fonts: ^6.2.1
  uuid: ^4.4.0
  intl: ^0.19.0
  connectivity_plus: ^6.0.3
  flutter_dotenv: ^5.1.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  build_runner: ^2.4.11
  freezed: ^2.5.2
  json_serializable: ^6.8.0
  injectable_generator: ^2.6.2
  hive_generator: ^2.0.1
  mockito: ^5.4.4
  bloc_test: ^9.1.7
  flutter_lints: ^3.0.0
```

---

## UI Design Tokens

```dart
// app_colors.dart — Dark-first design
static const Color background    = Color(0xFF0D0D0D);  // page background
static const Color surface       = Color(0xFF1A1A1A);  // cards, drawer, input bar
static const Color surfaceVariant= Color(0xFF262626);  // code blocks, secondary surfaces
static const Color primary       = Color(0xFF7C5CFC);  // brand purple — buttons, accents
static const Color onPrimary     = Color(0xFFFFFFFF);
static const Color textPrimary   = Color(0xFFE8E8E8);  // main text
static const Color textSecondary = Color(0xFF8A8A8A);  // labels, hints, timestamps
static const Color divider       = Color(0xFF2A2A2A);
static const Color error         = Color(0xFFFF4444);
```

---

## OpenAI SSE Streaming — Reference Implementation

```dart
Stream<String> streamCompletion({required List<Map<String, String>> messages}) {
  final controller = StreamController<String>();
  final client = http.Client();

  Future<void> run() async {
    final request = http.Request('POST', Uri.parse('$baseUrl/chat/completions'));
    request.headers['Authorization'] = 'Bearer $apiKey';
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode({'model': 'gpt-4o', 'stream': true, 'messages': messages});

    final response = await client.send(request);
    await for (final chunk in response.stream.transform(utf8.decoder)) {
      for (final line in chunk.split('\n').where((l) => l.startsWith('data: '))) {
        final data = line.substring(6).trim();
        if (data == '[DONE]') { await controller.close(); client.close(); return; }
        try {
          final token = (jsonDecode(data)['choices'][0]['delta']['content'] as String?);
          if (token != null && !controller.isClosed) controller.add(token);
        } catch (_) {}
      }
    }
    if (!controller.isClosed) await controller.close();
    client.close();
  }

  run().catchError((e) {
    if (!controller.isClosed) { controller.addError(e); controller.close(); }
  });

  return controller.stream;
}
```

---

## Common Mistakes — Never Do These

| Wrong                                     | Right                                        |
| ----------------------------------------- | -------------------------------------------- |
| BLoC imports `supabase` directly          | BLoC only calls use cases                    |
| Repository returns a Model                | Repository returns `Either<Failure, Entity>` |
| `StreamSubscription` inside freezed state | Hold it as a BLoC class field                |
| `context.read<X>()` after `await`         | Store bloc ref before `await`                |
| Navigation inside BLoC                    | `BlocListener` in widget tree                |
| `setState` in a page that has BLoC        | `BlocBuilder` / `BlocListener`               |
| Loading all messages at once              | Always paginate, page size 10                |
| Hardcoded strings                         | `AppConstants` class                         |
| Same Hive typeId for two models           | Each model has a unique typeId — never reuse |

---

### Rule 12: HydratedBloc — State Persistence Layer

HydratedBloc/HydratedCubit is PRIMARY state persistence.
Every BLoC and Cubit MUST extend HydratedBloc or HydratedCubit.

- HydratedBloc persists UI STATE only
- Hive persists DATA — conversations, messages, user model
- fromJson returns null if state cannot be restored safely
- toJson returns null for BLoCs with StreamSubscription fields
- HydratedStorage initializes in bootstrap.dart before Supabase

Add to pubspec.yaml dependencies:
hydrated_bloc: ^11.0.0
path_provider: ^2.1.3

---

### Rule 13: TTS — Real-Time PCM Streaming

Architecture: Stream WAV response from Groq → keep WAV header →
feed to just_audio StreamAudioSource in real time.

**Package changes:**
- Remove `flutter_pcm_sound`
- Add `just_audio: ^0.9.40`

**AppConstants changes:**
- `ttsBaseUrl`: `'https://api.openai.com/v1'` (TTS uses OpenAI; chat stays on Groq)
- `ttsModel`: `'tts-1'` (or `'gpt-4o-mini-tts'` via `TTS_MODEL`)
- `ttsVoice`: `'alloy'`
- `ttsResponseFormat`: `'wav'`
- `ttsMaxInputChars` / `ttsMaxChunks`: long replies are split into sequential
  chunks and streamed back-to-back (`chunkTtsInput`)

**Data layer:**
- `TtsDataSource.synthesize` returns `Stream<Uint8List>`
- Use `http.Client().send()` for streaming
- Do NOT skip WAV header — just_audio needs it
- Yield chunks immediately as they arrive

**SpeechCubit:**
- `AudioPlayer _player` from `just_audio`
- `PCMStreamAudioSource extends StreamAudioSource`
- `StreamSubscription<Uint8List>? _pcmSubscription`
- Feed chunks realtime, cache full bytes, replay from cache
- `fromJson`: `null`, `toJson`: `null`
- `SpeechState` and `SpeechStatus` untouched

---

## How To Use This File With Claude Code

**At the start of every Claude Code session, paste this:**

```
Read SKILL.md in the project root. Follow every rule in it without exception.
Do not simplify architecture. Do not skip layers. Current task: [YOUR TASK]
```

**To add a new feature:**

```
Using SKILL.md architecture, add [feature name].
Create all layers: entity → repository interface → datasource → repository impl → use cases → BLoC → page → widgets.
Follow naming conventions and Either<Failure,T> pattern from SKILL.md.
```

**To fix a bug:**

```
Bug: [describe it]. Using SKILL.md, identify which layer is broken.
Provide minimal fix without violating architecture. Explain root cause.
```

**To add a new API integration:**

```
Add [service] integration. Create a datasource in data/datasources/.
Wrap all calls in try/catch throwing typed exceptions from core/error/exceptions.dart.
Repository handles conversion to Either<Failure, Entity>.
```

---

## Getting Started Checklist

```
[ ] flutter create ai_chat_app --org com.yourcompany
[ ] Copy SKILL.md to project root (same level as pubspec.yaml)
[ ] Create Supabase project → run schema SQL from Rule 7
[ ] Create .env file: SUPABASE_URL, SUPABASE_ANON_KEY, OPENAI_API_KEY
[ ] Replace pubspec.yaml with the one above
[ ] flutter pub get
[ ] dart run build_runner build --delete-conflicting-outputs
[ ] Build order: auth → chat domain → chat data → chat BLoC → pages
```
