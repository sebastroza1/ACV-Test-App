import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/speech_test_result.dart';
import '../../domain/repositories/speech_repository.dart';
import '../datasources/speech_datasource.dart';

class SpeechRepositoryImpl implements SpeechRepository {
  final SpeechDataSource dataSource;
  SpeechRepositoryImpl(this.dataSource);

  @override
  Future<Result<SpeechTestResult>> runTest() async {
    try {
      final data = await dataSource.run();
      return Right(
        SpeechTestResult(
          wordsPerMinute: data['wpm'],
          pausesAboveThreshold: data['pauses'],
          errorRate: data['errorRate'],
          score: data['score'],
        ),
      );
    } catch (_) {
      return const Left(StorageFailure('Error al procesar test de habla'));
    }
  }
}
