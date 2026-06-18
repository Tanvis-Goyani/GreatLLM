// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:connectivity_plus/connectivity_plus.dart' as _i895;
import 'package:get_it/get_it.dart' as _i174;
import 'package:hive_ce/hive_ce.dart' as _i1055;
import 'package:injectable/injectable.dart' as _i526;
import 'package:supabase_flutter/supabase_flutter.dart' as _i454;
import 'package:uuid/uuid.dart' as _i706;

import '../core/network/network_info.dart' as _i6;
import '../core/theme/theme_cubit.dart' as _i596;
import '../features/auth/data/datasources/auth_data_sources.dart' as _i631;
import '../features/auth/data/models/user_model.dart' as _i437;
import '../features/auth/data/repositories/auth_repository_impl.dart' as _i570;
import '../features/auth/domain/repositories/auth_repository.dart' as _i869;
import '../features/auth/domain/usecases/auth_usecases.dart' as _i563;
import '../features/auth/presentation/bloc/auth_bloc.dart' as _i59;
import '../features/chat/data/datasources/chat_data_sources.dart' as _i46;
import '../features/chat/data/datasources/groq_tts_data_sources.dart' as _i367;
import '../features/chat/data/datasources/openai_data_sources.dart' as _i203;
import '../features/chat/data/models/conversation_model.dart' as _i598;
import '../features/chat/data/models/message_model.dart' as _i521;
import '../features/chat/data/repositories/chat_repository_impl.dart' as _i330;
import '../features/chat/domain/repositories/chat_repository.dart' as _i394;
import '../features/chat/domain/usecases/chat_usecases.dart' as _i469;
import '../features/chat/presentation/bloc/chat_bloc.dart' as _i717;
import '../features/chat/presentation/bloc/chat_draft_cubit.dart' as _i879;
import '../features/chat/presentation/bloc/conversation_list_bloc.dart'
    as _i858;
import '../features/chat/presentation/bloc/last_conversation_cubit.dart'
    as _i379;
import '../features/chat/presentation/bloc/speech_cubit.dart' as _i382;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    gh.factory<_i596.ThemeCubit>(() => _i596.ThemeCubit());
    gh.lazySingleton<_i367.TtsDataSource>(() => _i367.GroqTtsDataSourceImpl());
    gh.lazySingleton<_i203.OpenAIDataSource>(
      () => _i203.OpenAIDataSourceImpl(),
    );
    gh.lazySingleton<_i631.AuthRemoteDataSource>(
      () => _i631.AuthRemoteDataSourceImpl(gh<_i454.SupabaseClient>()),
    );
    gh.lazySingleton<_i631.AuthLocalDataSource>(
      () => _i631.AuthLocalDataSourceImpl(
        gh<_i1055.Box<_i437.UserModel>>(instanceName: 'userBox'),
      ),
    );
    gh.lazySingleton<_i46.ChatLocalDataSource>(
      () => _i46.ChatLocalDataSourceImpl(
        gh<_i1055.Box<_i598.ConversationModel>>(
          instanceName: 'conversationsBox',
        ),
        gh<_i1055.Box<_i521.MessageModel>>(instanceName: 'messagesBox'),
      ),
    );
    gh.lazySingleton<_i6.NetworkInfo>(
      () => _i6.NetworkInfoImpl(gh<_i895.Connectivity>()),
    );
    gh.lazySingleton<_i46.ChatRemoteDataSource>(
      () => _i46.ChatRemoteDataSourceImpl(
        gh<_i454.SupabaseClient>(),
        gh<_i706.Uuid>(),
      ),
    );
    gh.lazySingleton<_i394.ChatRepository>(
      () => _i330.ChatRepositoryImpl(
        gh<_i46.ChatRemoteDataSource>(),
        gh<_i46.ChatLocalDataSource>(),
        gh<_i203.OpenAIDataSource>(),
        gh<_i367.TtsDataSource>(),
        gh<_i6.NetworkInfo>(),
      ),
    );
    gh.lazySingleton<_i469.SendMessageUseCase>(
      () => _i469.SendMessageUseCase(gh<_i394.ChatRepository>()),
    );
    gh.lazySingleton<_i469.SavePartialMessageUseCase>(
      () => _i469.SavePartialMessageUseCase(gh<_i394.ChatRepository>()),
    );
    gh.lazySingleton<_i469.GetConversationsUseCase>(
      () => _i469.GetConversationsUseCase(gh<_i394.ChatRepository>()),
    );
    gh.lazySingleton<_i469.GetMessagesUseCase>(
      () => _i469.GetMessagesUseCase(gh<_i394.ChatRepository>()),
    );
    gh.lazySingleton<_i469.CreateConversationUseCase>(
      () => _i469.CreateConversationUseCase(gh<_i394.ChatRepository>()),
    );
    gh.lazySingleton<_i469.GetCachedConversationsUseCase>(
      () => _i469.GetCachedConversationsUseCase(gh<_i394.ChatRepository>()),
    );
    gh.lazySingleton<_i469.GetCachedMessagesUseCase>(
      () => _i469.GetCachedMessagesUseCase(gh<_i394.ChatRepository>()),
    );
    gh.lazySingleton<_i469.SynthesizeSpeechUseCase>(
      () => _i469.SynthesizeSpeechUseCase(gh<_i394.ChatRepository>()),
    );
    gh.factory<_i382.SpeechCubit>(
      () => _i382.SpeechCubit(gh<_i469.SynthesizeSpeechUseCase>()),
    );
    gh.lazySingleton<_i869.AuthRepository>(
      () => _i570.AuthRepositoryImpl(
        remoteDataSource: gh<_i631.AuthRemoteDataSource>(),
        localDataSource: gh<_i631.AuthLocalDataSource>(),
        networkInfo: gh<_i6.NetworkInfo>(),
      ),
    );
    gh.lazySingleton<_i563.SignInUseCase>(
      () => _i563.SignInUseCase(gh<_i869.AuthRepository>()),
    );
    gh.lazySingleton<_i563.SignUpUseCase>(
      () => _i563.SignUpUseCase(gh<_i869.AuthRepository>()),
    );
    gh.lazySingleton<_i563.SignOutUseCase>(
      () => _i563.SignOutUseCase(gh<_i869.AuthRepository>()),
    );
    gh.lazySingleton<_i563.GetCachedUserUseCase>(
      () => _i563.GetCachedUserUseCase(gh<_i869.AuthRepository>()),
    );
    gh.factory<_i717.ChatBloc>(
      () => _i717.ChatBloc(
        sendMessage: gh<_i469.SendMessageUseCase>(),
        savePartialMessage: gh<_i469.SavePartialMessageUseCase>(),
        getMessages: gh<_i469.GetMessagesUseCase>(),
        getCachedMessages: gh<_i469.GetCachedMessagesUseCase>(),
        createConversation: gh<_i469.CreateConversationUseCase>(),
      ),
    );
    gh.lazySingleton<_i59.AuthBloc>(
      () => _i59.AuthBloc(
        signIn: gh<_i563.SignInUseCase>(),
        signUp: gh<_i563.SignUpUseCase>(),
        signOut: gh<_i563.SignOutUseCase>(),
        getCachedUser: gh<_i563.GetCachedUserUseCase>(),
      ),
    );
    gh.lazySingleton<_i879.ChatDraftCubit>(
      () => _i879.ChatDraftCubit(gh<_i59.AuthBloc>()),
    );
    gh.lazySingleton<_i379.LastConversationCubit>(
      () => _i379.LastConversationCubit(gh<_i59.AuthBloc>()),
    );
    gh.factory<_i858.ConversationListBloc>(
      () => _i858.ConversationListBloc(
        getConversations: gh<_i469.GetConversationsUseCase>(),
        getCachedConversations: gh<_i469.GetCachedConversationsUseCase>(),
        authBloc: gh<_i59.AuthBloc>(),
      ),
    );
    return this;
  }
}
