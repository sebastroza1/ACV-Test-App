import 'package:dartz/dartz.dart';

import '../errors/failures.dart';

/// Alias semántico para resultados de operaciones de dominio/datos.
typedef Result<T> = Either<Failure, T>;
