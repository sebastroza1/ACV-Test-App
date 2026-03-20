part of 'result_test_bloc.dart';

sealed class ResultTestEvent extends Equatable {
  const ResultTestEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class ResultStarted extends ResultTestEvent {
  const ResultStarted(this.payload);

  final ResultRoutePayload payload;

  @override
  List<Object?> get props => <Object?>[payload];
}
