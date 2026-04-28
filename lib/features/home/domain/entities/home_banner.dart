import 'package:flutter/foundation.dart';

/// Visual treatment requested by the admin/franchisee for a banner.
///
/// Mirrors the `theme` column on `franchise-service.banners` —
/// keep in sync with `BannerEntity.theme` in the backend.
enum HomeBannerTheme {
  /// Brand-yellow plate with black ink. Best for promo copy where text
  /// dominates and the picture (if any) plays a supporting role.
  yellow,

  /// Graphite plate with white ink. Premium feel; pairs well with
  /// product / equipment shots.
  black,

  /// Full-bleed photographic hero with a bottom-up scrim.
  photo;

  static HomeBannerTheme fromJson(String? raw) {
    switch (raw) {
      case 'black':
        return HomeBannerTheme.black;
      case 'photo':
        return HomeBannerTheme.photo;
      case 'yellow':
      default:
        return HomeBannerTheme.yellow;
    }
  }
}

@immutable
class HomeBanner {
  const HomeBanner({
    required this.id,
    required this.imageUrl,
    required this.theme,
    this.title,
    this.subtitle,
    this.linkUrl,
    this.ctaLabel,
    this.kind,
    this.accentPrice,
  });

  factory HomeBanner.fromJson(Map<String, dynamic> json) => HomeBanner(
        id: json['id'] as String,
        imageUrl: (json['imageUrl'] ?? '') as String,
        theme: HomeBannerTheme.fromJson(json['theme'] as String?),
        title: json['title'] as String?,
        subtitle: json['subtitle'] as String?,
        linkUrl: json['linkUrl'] as String?,
        ctaLabel: json['ctaLabel'] as String?,
        kind: json['kind'] as String?,
        accentPrice: json['accentPrice'] as String?,
      );

  final String id;
  final String imageUrl;
  final HomeBannerTheme theme;
  final String? title;
  final String? subtitle;
  final String? linkUrl;
  final String? ctaLabel;
  final String? kind;
  final String? accentPrice;

  HomeBanner copyWith({String? imageUrl}) => HomeBanner(
        id: id,
        imageUrl: imageUrl ?? this.imageUrl,
        theme: theme,
        title: title,
        subtitle: subtitle,
        linkUrl: linkUrl,
        ctaLabel: ctaLabel,
        kind: kind,
        accentPrice: accentPrice,
      );
}
