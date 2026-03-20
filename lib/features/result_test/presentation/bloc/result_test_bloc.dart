import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/final_assessment.dart';
import '../../domain/entities/fast_test_input.dart';
import '../../domain/usecases/calculate_final_assessment_usecase.dart';
import '../pages/result_page.dart';

part 'result_test_event.dart';
part 'result_test_state.dart';

class ResultTestBloc extends Bloc<ResultTestEvent, ResultTestState> {
  ResultTestBloc(this._calculateFinalAssessmentUseCase) : super(const ResultTestState()) {
    on<ResultStarted>(_onStarted);
  }

  final CalculateFinalAssessmentUseCase _calculateFinalAssessmentUseCase;

  Future<void> _onStarted(ResultStarted event, Emitter<ResultTestState> emit) async {
    emit(state.copyWith(status: ResultTestStatus.loading));
    final FinalAssessment result = _calculateFinalAssessmentUseCase(
      FastTestInput(
        speech: event.payload.speechAssessment,
        face: event.payload.faceAssessment,
        arm: event.payload.armAssessment,
      ),
    );
    emit(state.copyWith(status: ResultTestStatus.success, assessment: result));
  }
}
