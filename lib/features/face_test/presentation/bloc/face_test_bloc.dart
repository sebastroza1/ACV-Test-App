import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_result.dart';
import '../../domain/entities/face_assessment.dart';
import '../../domain/usecases/run_face_test_usecase.dart';

part 'face_test_event.dart';
part 'face_test_state.dart';

class FaceTestBloc extends Bloc<FaceTestEvent, FaceTestState> {
  FaceTestBloc(this._runFaceTestUseCase) : super(const FaceTestState()) {
    on<FaceTestStarted>(_onStarted);
    on<FaceTestRetried>((FaceTestRetried event, Emitter<FaceTestState> emit) {
      emit(const FaceTestState());
    });
  }

  final RunFaceTestUseCase _runFaceTestUseCase;

  Future<void> _onStarted(FaceTestStarted event, Emitter<FaceTestState> emit) async {
    emit(state.copyWith(status: FaceTestStatus.loading));
    final AppResult<FaceAssessment> result = await _runFaceTestUseCase();
    result.when(
      success: (FaceAssessment data) => emit(
        state.copyWith(status: FaceTestStatus.success, assessment: data),
      ),
      failure: (error) => emit(
        state.copyWith(status: FaceTestStatus.failure, errorMessage: error.message),
      ),
    );
  }
}
