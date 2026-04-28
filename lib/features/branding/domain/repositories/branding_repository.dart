import 'package:fpdart/fpdart.dart';

import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/features/branding/domain/entities/branding.dart';

abstract class BrandingRepository {
  Future<Either<Failure, Branding>> get();
}
