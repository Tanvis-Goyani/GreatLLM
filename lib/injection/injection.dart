import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:injectable/injectable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/hive_constants.dart';
import '../features/auth/data/models/user_model.dart';
import '../features/chat/data/models/conversation_model.dart';
import '../features/chat/data/models/message_model.dart';
import 'injection.config.dart';

final getIt = GetIt.instance;

@InjectableInit(
  initializerName: 'init',
  preferRelativeImports: true,
  asExtension: true,
)
Future<void> configureDependencies() async {
  getIt.registerLazySingleton<SupabaseClient>(() => Supabase.instance.client);

  getIt.registerLazySingleton<Uuid>(() => const Uuid());

  getIt.registerLazySingleton<Connectivity>(() => Connectivity());

  getIt.registerLazySingleton<Box<UserModel>>(
    () => Hive.box<UserModel>(HiveConstants.userBox),
    instanceName: HiveConstants.userBox,
  );

  getIt.registerLazySingleton<Box<ConversationModel>>(
    () => Hive.box<ConversationModel>(HiveConstants.conversationsBox),
    instanceName: HiveConstants.conversationsBox,
  );

  getIt.registerLazySingleton<Box<MessageModel>>(
    () => Hive.box<MessageModel>(HiveConstants.messagesBox),
    instanceName: HiveConstants.messagesBox,
  );

  getIt.init();
}
