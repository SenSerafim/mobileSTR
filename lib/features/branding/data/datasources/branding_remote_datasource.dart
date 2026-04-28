import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/features/branding/data/dto/branding_dto.dart';
import 'package:str_mobile/features/branding/domain/entities/branding.dart';

class BrandingRemoteDatasource {
  BrandingRemoteDatasource(this._dio);

  final Dio _dio;

  Future<Branding> fetch() async {
    final response = await _dio.get<dynamic>(ConfigEndpoints.branding);
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      return Branding.fallback();
    }
    return BrandingDto.fromJson(data).toEntity();
  }
}

final brandingRemoteDatasourceProvider = Provider<BrandingRemoteDatasource>(
  (ref) => BrandingRemoteDatasource(ref.watch(dioProvider)),
);
