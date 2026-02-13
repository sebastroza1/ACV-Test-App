import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/arm_test_result.dart';
import '../../domain/repositories/arm_repository.dart';
import '../datasources/arm_datasource.dart';

class ArmRepositoryImpl implements ArmRepository {
  final ArmDataSource dataSource;
  ArmRepositoryImpl(this.dataSource);

  @override
  Future<Result<ArmTestResult>> runTest() async {
    try {
      final data = await dataSource.run();
      return Right(
        ArmTestResult(
          symmetry: data['symmetry'],
          delayMs: data['delayMs'],
          stability: data['stability'],
          score: data['score'],
        ),
      );
    } catch (_) {
      return const Left(StorageFailure('Error en prueba de brazos'));
    }
  }
}
