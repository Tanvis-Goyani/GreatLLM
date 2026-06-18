import 'package:flutter_test/flutter_test.dart';
import 'package:greatllm/app/router/app_router.dart';
import 'package:greatllm/app/router/app_routes.dart';
import 'package:greatllm/features/chat/presentation/bloc/chat_draft_cubit.dart';

void main() {
  group('resumeLocation (cold-start / post-login destination)', () {
    test('no last-viewed conversation → Home', () {
      expect(
        resumeLocation(lastViewed: null, newChatHasDraft: false),
        AppRoutes.home,
      );
    });

    test('after sign-out (everything cleared) → Home, never a conversation', () {
      // F1 regression: a cleared LastConversationCubit yields null → Home, so a
      // new user can never be routed into the previous user's chat.
      expect(
        resumeLocation(lastViewed: null, newChatHasDraft: true),
        AppRoutes.home,
      );
    });

    test('new chat with an unsent draft → chat', () {
      expect(
        resumeLocation(
          lastViewed: ChatDraftCubit.newChatKey,
          newChatHasDraft: true,
        ),
        AppRoutes.chat,
      );
    });

    test('new chat with no draft → Home', () {
      expect(
        resumeLocation(
          lastViewed: ChatDraftCubit.newChatKey,
          newChatHasDraft: false,
        ),
        AppRoutes.home,
      );
    });

    test('a real conversation → that conversation (regardless of draft)', () {
      expect(
        resumeLocation(lastViewed: 'conv-42', newChatHasDraft: false),
        '${AppRoutes.chat}?id=conv-42',
      );
    });
  });
}
