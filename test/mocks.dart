import 'package:greatllm/core/network/network_info.dart';
import 'package:greatllm/features/auth/domain/usecases/auth_usecases.dart';
import 'package:greatllm/features/chat/data/datasources/chat_data_sources.dart';
import 'package:greatllm/features/chat/data/datasources/groq_tts_data_sources.dart';
import 'package:greatllm/features/chat/data/datasources/openai_data_sources.dart';
import 'package:greatllm/features/chat/domain/usecases/chat_usecases.dart';
import 'package:mockito/annotations.dart';

// Run `dart run build_runner build` to generate `mocks.mocks.dart`.
@GenerateNiceMocks([
  MockSpec<SignInUseCase>(),
  MockSpec<SignUpUseCase>(),
  MockSpec<SignOutUseCase>(),
  MockSpec<GetCachedUserUseCase>(),
  MockSpec<NetworkInfo>(),
  MockSpec<ChatRemoteDataSource>(),
  MockSpec<ChatLocalDataSource>(),
  MockSpec<OpenAIDataSource>(),
  MockSpec<TtsDataSource>(),
  MockSpec<SendMessageUseCase>(),
  MockSpec<SavePartialMessageUseCase>(),
  MockSpec<GetMessagesUseCase>(),
  MockSpec<GetCachedMessagesUseCase>(),
  MockSpec<CreateConversationUseCase>(),
])
void main() {}
