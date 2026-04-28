import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/config/app_endpoints.dart';
import 'package:str_mobile/core/network/dio_client.dart';
import 'package:str_mobile/features/home/domain/entities/home_banner.dart';
import 'package:str_mobile/features/home/domain/entities/home_public_review.dart';
import 'package:str_mobile/features/home/domain/entities/home_story.dart';

/// Public read-only content: admin-authored banners, stories, and the
/// cross-master public review feed used by the home screen's social-proof
/// section. All three endpoints are public (no JWT) and safe to cache.
class ContentRemoteDatasource {
  ContentRemoteDatasource(this._dio);
  final Dio _dio;

  /// Home carousel feed.
  ///
  /// Backend-side this is the `/content/public/hero-slides` endpoint —
  /// the same one that powers the web home (`HeroSliderWrapper`). It has
  /// franchise-scope wiring: when a city has a lead-franchisee, that
  /// partner's slides are returned; otherwise it falls back to superadmin
  /// slides. The legacy `/content/public/banners` table has no
  /// franchisee CRUD in the backend and is empty in production —
  /// previously the mobile bound to it and saw nothing despite admin
  /// having content under "hero-slides".
  ///
  /// Hero-slides have a richer model (layout, bullets[], buttons[]) than
  /// the mobile [HomeBanner] DTO; we adapt the most relevant fields and
  /// drop the rest. The first button (if any) becomes the CTA;
  /// `layout=image-bg` maps to the photo theme; "graphite/dark/black"
  /// background colours render on the dark plate.
  Future<List<HomeBanner>> banners({String? cityId}) async {
    final res = await _dio.get<dynamic>(
      ContentEndpoints.publicHeroSlides,
      queryParameters: {
        if (cityId != null && cityId.isNotEmpty) 'cityId': cityId,
      },
    );
    final data = res.data;
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(_heroSlideToBanner)
        .toList();
  }

  HomeBanner _heroSlideToBanner(Map<String, dynamic> json) {
    final buttons = (json['buttons'] as List?) ?? const [];
    final firstButton = buttons.isNotEmpty && buttons.first is Map
        ? buttons.first as Map<String, dynamic>
        : const <String, dynamic>{};
    final layout = (json['layout'] as String?) ?? 'brand';
    final bg = (json['backgroundColor'] as String?)?.toLowerCase() ?? '';
    final hasImage = (json['imageUrl'] as String?)?.isNotEmpty ?? false;

    final HomeBannerTheme theme;
    if (layout == 'image-bg' && hasImage) {
      theme = HomeBannerTheme.photo;
    } else if (bg.contains('graphite') ||
        bg.contains('dark') ||
        bg.contains('black')) {
      theme = HomeBannerTheme.black;
    } else {
      theme = HomeBannerTheme.yellow;
    }

    return HomeBanner(
      id: json['id'] as String,
      imageUrl: (json['imageUrl'] ?? '') as String,
      theme: theme,
      title: json['headline'] as String?,
      subtitle: json['sub'] as String?,
      linkUrl: firstButton['href'] as String?,
      ctaLabel: firstButton['label'] as String?,
      kind: null,
      accentPrice: null,
    );
  }

  Future<List<HomeStory>> stories() async {
    final res = await _dio.get<dynamic>(ContentEndpoints.publicStories);
    final data = res.data;
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(HomeStory.fromJson)
        .toList();
  }

  /// Public review feed across all masters. Thin wrapper — returns only the
  /// `data` array unwrapped; pagination meta is not needed on the home page.
  Future<List<HomePublicReview>> publicReviews({int limit = 10}) async {
    final res = await _dio.get<dynamic>(
      ReviewEndpoints.publicFeed,
      queryParameters: {'page': 1, 'limit': limit},
    );
    final data = res.data;
    if (data is Map<String, dynamic>) {
      final list = (data['data'] as List?) ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(HomePublicReview.fromJson)
          .toList();
    }
    if (data is List) {
      return data
          .whereType<Map<String, dynamic>>()
          .map(HomePublicReview.fromJson)
          .toList();
    }
    return const [];
  }
}

final contentRemoteDatasourceProvider = Provider<ContentRemoteDatasource>(
  (ref) => ContentRemoteDatasource(ref.watch(dioProvider)),
);
