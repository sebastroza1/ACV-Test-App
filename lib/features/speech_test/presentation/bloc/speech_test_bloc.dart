import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection_container.dart';
import '../../domain/entities/speech_test_result.dart';
import '../../domain/usecases/run_speech_test_usecase.dart';

part 'speech_test_event.dart';
part 'speech_test_state.dart';

class SpeechTestBloc extends Bloc<SpeechTestEvent, SpeechTestState> {
  final RunSpeechTestUseCase _run = sl<RunSpeechTestUseCase>();

  SpeechTestBloc() : super(const SpeechTestState.initial()) {
    on<SpeechTestStarted>(_onStart);
  }

  Future<void> _onStart(SpeechTestStarted event, Emitter<SpeechTestState> emit) async {
    emit(state.copyWith(status: SpeechStatus.loading));
    final result = await _run();
    result.fold(
      (failure) => emit(state.copyWith(status: SpeechStatus.error, message: failure.message)),
      (data) => emit(state.copyWith(status: SpeechStatus.loaded, result: data)),
    );
  }
}
