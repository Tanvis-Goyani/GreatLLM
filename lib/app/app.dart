import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/constants/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_cubit.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/chat/presentation/bloc/chat_draft_cubit.dart';
import '../features/chat/presentation/bloc/conversation_list_bloc.dart';
import '../features/chat/presentation/bloc/last_conversation_cubit.dart';
import '../injection/injection.dart';
import 'router/app_router.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>(create: (_) => getIt<ThemeCubit>()),
        BlocProvider<AuthBloc>(
          create: (_) => getIt<AuthBloc>()..add(const AuthCheckStatusEvent()),
          lazy: false, // Check auth immediately on app start
        ),
        BlocProvider<ConversationListBloc>(
          create: (_) => getIt<ConversationListBloc>(),
        ),
        BlocProvider<ChatDraftCubit>(
          create: (_) => getIt<ChatDraftCubit>(),
        ),
        BlocProvider<LastConversationCubit>(
          create: (_) => getIt<LastConversationCubit>(),
        ),
      ],
      child: Builder(
        builder: (context) {
          // Router depends on AuthBloc, so build after providers are ready.
          final router = AppRouter(authBloc: context.read<AuthBloc>()).router;
          return BlocBuilder<ThemeCubit, ThemeMode>(
            builder: (context, themeMode) {
              return MaterialApp.router(
                title: AppStrings.appName,
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: themeMode,
                routerConfig: router,
              );
            },
          );
        },
      ),
    );
  }
}
