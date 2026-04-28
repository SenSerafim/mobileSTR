import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart';

import 'package:str_mobile/core/error/failure.dart';
import 'package:str_mobile/core/error/failure_mapper.dart';
import 'package:str_mobile/features/branding/data/datasources/branding_remote_datasource.dart';
import 'package:str_mobile/features/branding/domain/entities/branding.dart';
import 'package:str_mobile/features/branding/domain/repositories/branding_repository.dart';

class BrandingRepositoryImpl implements BrandingRepository {
  BrandingRepositoryImpl(this._remote);

  final BrandingRemoteDatasource _remote;

  @override
  Future<Either<Failure, Branding>> get() async {
    try {
      final branding = await _remote.fetch();
      return Right(branding);
    } on Object catch (e) {
      return Left(mapException(e));
    }
  }
}

final brandingRepositoryProvider = Provider<BrandingRepository>(
  (ref) => BrandingRepositoryImpl(ref.watch(brandingRemoteDatasourceProvider)),
);
