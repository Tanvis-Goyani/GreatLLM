/// Centralised user-facing copy. Keeping strings here (instead of scattered
/// literals) gives a single source of truth and a clean path to localisation.
class AppStrings {
  AppStrings._();

  // ── Brand ──────────────────────────────────────────────────────────────────
  static const String appName = 'GreatLLM';

  // ── Auth ───────────────────────────────────────────────────────────────────
  static const String welcomeBack = 'Welcome back';
  static const String signInSubtitle = 'Sign in to continue your conversations.';
  static const String createAccount = 'Create account';
  static const String signUpSubtitle = 'Start chatting with GreatLLM today.';

  static const String nameLabel = 'Name';
  static const String nameHint = 'What should we call you?';
  static const String emailLabel = 'Email';
  static const String emailHint = 'you@gmail.com';
  static const String passwordLabel = 'Password';
  static const String passwordHint = '••••••••';
  static const String minCharsHint = 'Min 6 characters';
  static const String confirmPasswordLabel = 'Confirm password';
  static const String confirmPasswordHint = 'Re-enter password';

  static const String signInCta = 'Log in';
  static const String createAccountCta = 'Create account';
  static const String noAccountPrompt = "Don't have an account? ";
  static const String haveAccountPrompt = 'Already have an account? ';
  static const String signUpLink = 'Sign up';
  static const String signInLink = 'Sign in';

  // ── Validation ─────────────────────────────────────────────────────────────
  static const String nameRequired = 'Name is required';
  static const String emailRequired = 'Email is required';
  static const String emailInvalid = 'Enter a valid email';
  static const String emailDisposable =
      'Please use a real, permanent email address';
  static const String passwordRequired = 'Password is required';
  static const String minSixChars = 'Min 6 characters';
  static const String passwordsDontMatch = 'Passwords do not match';

  // ── Home ───────────────────────────────────────────────────────────────────
  static const String goodMorning = 'Good morning';
  static const String goodAfternoon = 'Good afternoon';
  static const String goodEvening = 'Good evening';
  static const String fallbackName = 'there';
  static const String recents = 'RECENTS';
  static const String newChat = 'New chat';
  static const String home = 'Home';
  static const String noConversations = 'No conversations yet';
  static const String startNewChatHint = 'Start a new chat above to begin.';

  // ── Chat ───────────────────────────────────────────────────────────────────
  static const String messageHint = 'Message GreatLLM…';
  static const String stopped = 'Stopped';
  static const String copy = 'Copy';
  static const String copied = 'Copied';
  static const String howCanIHelp = 'How can I help?';
  static String howCanIHelpNamed(String firstName) => 'How can I help, $firstName?';
  static const String emptyChatSubtitle =
      'Ask anything — code, ideas, writing, or a quick answer.';

  // ── Generic / errors ───────────────────────────────────────────────────────
  static const String back = 'Back';
  static const String somethingWentWrong = 'Something went wrong';
  static const String offline =
      'No internet connection. Please check your network and try again.';
  static const String offlineNewChat =
      "You're offline — start a new chat when you're back online.";
  static const String couldNotStart =
      'Could not start.\nCheck your connection and try again.';
  static const String tryAgain = 'Try again';
  static const String starting = 'Starting…';
}
