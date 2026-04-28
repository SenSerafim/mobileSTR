/// Sealed domain failure. Data layer maps exceptions → [Failure] via
/// `failure_mapper.dart`. Feature repositories surface only [Failure].
sealed class Failure {
  const Failure();
}

final class NetworkFailure extends Failure {
  const NetworkFailure();
}

final class TimeoutFailure extends Failure {
  const TimeoutFailure();
}

final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure();
}

final class ForbiddenFailure extends Failure {
  const ForbiddenFailure(this.code);
  final String? code;
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure();
}

final class ValidationFailure extends Failure {
  const ValidationFailure(this.errors);
  final Map<String, List<String>> errors;
}

final class ServerFailure extends Failure {
  const ServerFailure({required this.code, required this.message});
  final String code;
  final String message;
}

final class UnknownFailure extends Failure {
  const UnknownFailure(this.cause);
  final Object cause;
}
