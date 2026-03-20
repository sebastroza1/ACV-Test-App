import 'package:equatable/equatable.dart';

class AppError extends Equatable {
  const AppError({required this.message, this.code = 'unknown'});

  final String message;
  final String code;

  @override
  List<Object?> get props => <Object?>[message, code];
}
