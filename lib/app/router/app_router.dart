import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/chat/presentation/bloc/chat_draft_cubit.dart';
import '../../features/chat/presentation/bloc/last_conversation_cubit.dart';
import '../../injection/injection.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/signup_page.dart';
import '../../features/chat/presentation/pages/chat_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../splash_screen.dart';
import 'app_routes.dart';

/// Where an authenticated user lands on cold start / after login. Pure function
/// (no getIt, no context) so the resume matrix is unit-testable.
///
/// - [lastViewed] null → Home (no conversation to resume, or signed out/cleared).
/// - [lastViewed] == [ChatDraftCubit.newChatKey] → the new chat only when it
///   still holds an unsent draft ([newChatHasDraft]); otherwise Home.
/// - otherwise → that conversation.
String resumeLocation({
  required String? lastViewed,
  required bool newChatHasDraft,
}) {
  if (lastViewed == null) return AppRoutes.home;
  if (lastViewed == ChatDraftCubit.newChatKey) {
    return newChatHasDraft ? AppRoutes.chat : AppRoutes.home;
  }
  return '${AppRoutes.chat}?id=$lastViewed';
}

/// Central app router. Holds a [GoRouter] whose redirect guard reacts to
/// every [AuthBloc] state change via [GoRouterRefreshStream].
class AppRouter {
  final AuthBloc authBloc;

  AppRouter({required this.authBloc});

  late final GoRouter router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: GoRouterRefreshStream(authBloc.stream),
    redirect: (context, state) {
      final status = authBloc.state.status;
      final loc = state.matchedLocation;
      final onSplash = loc == AppRoutes.splash;
      final onAuth = loc == AppRoutes.login || loc == AppRoutes.signup;

      // While auth is resolving — cold start AND the logout transition — park on
      // the splash so neither Home nor Login ever flashes. BUT if we're on an
      // auth screen (an in-progress sign-in/up), stay there so the button loader
      // shows and any error SnackBar still reaches the user.
      if (status == AuthStatus.initial || status == AuthStatus.loading) {
        if (onAuth) return null;
        return onSplash ? null : AppRoutes.splash;
      }

      if (status == AuthStatus.authenticated) {
        if (onSplash || onAuth) {
          // Resume the conversation the user was last viewing (preserved across
          // a crash; cleared on a deliberate exit to Home and on sign-out).
          return resumeLocation(
            lastViewed: getIt<LastConversationCubit>().state,
            newChatHasDraft: getIt<ChatDraftCubit>()
                .getDraft(ChatDraftCubit.newChatKey)
                .isNotEmpty,
          );
        }
        return null;
      }

      // Resolved logged-out: send to Login unless already on an auth screen.
      return onAuth ? null : AppRoutes.login;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.signup,
        builder: (context, state) => const SignupPage(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: AppRoutes.chat,
        builder: (context, state) =>
            ChatPage(initialConversationId: state.uri.queryParameters['id']),
      ),
    ],
  );
}

/// Bridges a [Stream] (e.g. a BLoC stream) to a [Listenable] so GoRouter can
/// re-run its [redirect] whenever auth state changes.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen(
      (dynamic _) => notifyListeners(),
    );
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
