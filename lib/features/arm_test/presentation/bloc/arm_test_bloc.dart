import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/app_result.dart';
import '../../domain/entities/arm_assessment.dart';
import '../../domain/usecases/run_arm_test_usecase.dart';

part 'arm_test_event.dart';
part 'arm_test_state.dart';

class ArmTestBloc extends Bloc<ArmTestEvent, ArmTestState> {
  ArmTestBloc(this._runArmTestUseCase) : super(const ArmTestState()) {
    on<ArmTestStarted>(_onStarted);
    on<ArmTestRetried>((ArmTestRetried event, Emitter<ArmTestState> emit) {
      emit(const ArmTestState());
    });
  }

  final RunArmTestUseCase _runArmTestUseCase;

  Future<void> _onStarted(ArmTestStarted event, Emitter<ArmTestState> emit) async {
    emit(state.copyWith(status: ArmTestStatus.loading));
    final AppResult<ArmAssessment> result = await _runArmTestUseCase();
    result.when(
      success: (ArmAssessment data) => emit(state.copyWith(status: ArmTestStatus.success, assessment: data)),
      failure: (error) => emit(state.copyWith(status: ArmTestStatus.failure, errorMessage: error.message)),
    );
  }
}
