import 'package:dartz/dartz.dart';

import '../error/failures.dart';

/// Base use case for async operations returning Either
abstract class UseCase<T, Params> {
  Future<Either<Failure, T>> call(Params params);
}

/// Base use case for stream operations (e.g. chat streaming)
abstract class StreamUseCase<T, Params> {
  Future<Either<Failure, Stream<T>>> call(Params params);
}

/// Use case with no parameters
class NoParams {
  const NoParams();
}
