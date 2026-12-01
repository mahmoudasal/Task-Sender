import 'failure.dart';

/// Result of a repository call or use case: either [Success] or [Err].
sealed class ApiResult<T> {
  const ApiResult();

  R fold<R>(
    R Function(Failure failure) onFailure,
    R Function(T data) onSuccess,
  ) {
    return switch (this) {
      Success<T>(:final data) => onSuccess(data),
      Err<T>(:final failure) => onFailure(failure),
    };
  }

  bool get isSuccess => this is Success<T>;

  /// The data on success, otherwise `null`.
  T? get dataOrNull => switch (this) {
    Success<T>(:final data) => data,
    Err<T>() => null,
  };
}

class Success<T> extends ApiResult<T> {
  final T data;
  const Success(this.data);
}

class Err<T> extends ApiResult<T> {
  final Failure failure;
  const Err(this.failure);
}
