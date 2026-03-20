import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_result.dart';
import '../../domain/entities/speech_assessment.dart';
import '../../domain/usecases/run_speech_test_usecase.dart';

part 'speech_test_event.dart';
part 'speech_test_state.dart';

class SpeechTestBloc extends Bloc<SpeechTestEvent, SpeechTestState> {
  SpeechTestBloc(this._runSpeechTestUseCase) : super(const SpeechTestState()) {
    on<SpeechTestStarted>(_onStarted);
    on<SpeechTestRetried>((SpeechTestRetried event, Emitter<SpeechTestState> emit) {
      emit(const SpeechTestState());
    });
  }

  final RunSpeechTestUseCase _runSpeechTestUseCase;

  Future<void> _onStarted(
    SpeechTestStarted event,
    Emitter<SpeechTestState> emit,
  ) async {
    emit(state.copyWith(status: SpeechTestStatus.loading));
    final AppResult<SpeechAssessment> result =
        await _runSpeechTestUseCase(expectedPhrase: event.expectedPhrase);
    result.when(
      success: (SpeechAssessment data) => emit(
        state.copyWith(status: SpeechTestStatus.success, assessment: data),
      ),
      failure: (error) => emit(
        state.copyWith(status: SpeechTestStatus.failure, errorMessage: error.message),
      ),
    );
  }
}
