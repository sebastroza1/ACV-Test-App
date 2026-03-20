import 'app_error.dart';

sealed class AppResult<T> {
  const AppResult();

  R when<R>({
    required R Function(T data) success,
    required R Function(AppError error) failure,
  });
}

class Success<T> extends AppResult<T> {
  const Success(this.data);

  final T data;

  @override
  R when<R>({
    required R Function(T data) success,
    required R Function(AppError error) failure,
  }) => success(data);
}

class Failure<T> extends AppResult<T> {
  const Failure(this.error);

  final AppError error;

  @override
  R when<R>({
    required R Function(T data) success,
    required R Function(AppError error) failure,
  }) => failure(error);
}
