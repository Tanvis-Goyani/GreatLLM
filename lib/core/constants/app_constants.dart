class AppConstants {
  AppConstants._();

  // Pagination. Conversation page size == cache window so the first page shows
  // the full cached 15 instantly (offline-friendly); messages page in 20s.
  static const int conversationPageSize = 15;
  static const int messagePageSize = 20;

  // Hive rolling-window cache sizes (instant first paint + offline).
  // Supabase remains the unbounded source of truth; Hive holds only the
  // most-recent slice and evicts older items past these limits.
  static const int conversationCacheSize = 15;
  static const int messageCacheSize = 40;

  // LLM (Groq — OpenAI-compatible API)
  static const String openAiBaseUrl = 'https://api.groq.com/openai/v1';
  static const String openAiModel = 'llama-3.3-70b-versatile';
  static const String systemPrompt =
      'You are a helpful AI assistant. Be concise, clear, and thoughtful.';
  // Cap the conversation history sent to the LLM each turn so long chats don't
  // grow the request unbounded (cost) or eventually exceed the context window
  // (413 / token-limit errors). Keeps the most recent N non-partial messages.
  static const int maxHistoryMessages = 40;

  // Timeouts
  static const Duration requestTimeout = Duration(seconds: 30);

  // Text-to-speech (OpenAI — OpenAI-compatible POST /audio/speech). Configured
  // separately from chat (which still uses the Groq endpoint above): TTS needs
  // its own OpenAI key in `TTS_API_KEY` because `OPENAI_API_KEY` is the Groq key.
  // Groq's only TTS model (orpheus) caps input at 200 chars/request, which fails
  // for any non-trivial reply, so voice generation points at OpenAI instead.
  static const String ttsBaseUrl = 'https://api.openai.com/v1';
  static const String ttsModel = 'tts-1'; // or 'gpt-4o-mini-tts' via TTS_MODEL
  static const String ttsVoice = 'alloy'; // alloy/echo/fable/onyx/nova/shimmer
  static const String ttsResponseFormat = 'wav';
  static const int ttsSampleRate = 24000;
  // OpenAI caps a single request (tts-1: 4096 chars; gpt-4o-mini-tts: ~2000
  // tokens). 4096 is safe for both; longer replies are split into sequential
  // chunks ([_chunk]) and streamed back-to-back so the whole reply is spoken.
  static const int ttsMaxInputChars = 4096;
  // Runaway guard on chunk count (~60 × 4096 ≈ 245k chars ≈ ~40k words) so a
  // pathologically long reply can't fan out into hundreds of API calls.
  static const int ttsMaxChunks = 60;
}
