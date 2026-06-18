/// Single source of truth for Supabase table, column, and metadata names.
/// Using these instead of bare string literals turns a typo into a compile
/// error site (and makes a schema rename a one-place change).
class SupabaseTables {
  SupabaseTables._();
  static const String conversations = 'conversations';
  static const String messages = 'messages';
}

class ConversationColumns {
  ConversationColumns._();
  static const String id = 'id';
  static const String userId = 'user_id';
  static const String title = 'title';
  static const String createdAt = 'created_at';
  static const String updatedAt = 'updated_at';
}

class MessageColumns {
  MessageColumns._();
  static const String id = 'id';
  static const String conversationId = 'conversation_id';
  static const String role = 'role';
  static const String content = 'content';
  static const String isPartial = 'is_partial';
  static const String createdAt = 'created_at';
}

/// Keys stored in a Supabase auth user's metadata.
class UserMetadataKeys {
  UserMetadataKeys._();
  static const String displayName = 'display_name';
}
