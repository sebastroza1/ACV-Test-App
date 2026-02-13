import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/face_test_result.dart';
import '../../domain/repositories/face_repository.dart';
import '../datasources/face_datasource.dart';

class FaceRepositoryImpl implements FaceRepository {
  final FaceDataSource dataSource;
  FaceRepositoryImpl(this.dataSource);

  @override
  Future<Result<FaceTestResult>> runTest() async {
    try {
      final data = await dataSource.run();
      return Right(FaceTestResult(asymmetry: data['asymmetry'], score: data['score']));
    } catch (_) {
      return const Left(StorageFailure('Error en prueba facial'));
    }
  }
}
