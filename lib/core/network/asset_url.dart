import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:str_mobile/core/config/app_config.dart';

/// Снимает с `baseUrl` хвост `/api/v1` (или `/api/vN`), оставляя bare origin.
/// Backend отдаёт URL картинок как `/uploads/...` или `/brand/...` — это
/// относительные пути, их нужно префиксить origin'ом, иначе
/// `CachedNetworkImage` падает с "No host specified in URI".
String _apiOrigin(String baseUrl) =>
    baseUrl.replaceFirst(RegExp(r'/api/v\d+/?$'), '');

/// Превращает относительный (или protocol-relative) URL в абсолютный.
/// Пустые и уже абсолютные URL возвращаются как есть.
String absolutizeAssetUrl(String? url, String origin) {
  if (url == null || url.isEmpty) return '';
  if (url.startsWith('http://') || url.startsWith('https://')) return url;
  if (url.startsWith('//')) return 'https:$url';
  if (url.startsWith('/')) return '$origin$url';
  return url;
}

/// Удобный provider — источник `origin` для абсолютизации asset-URL.
final apiOriginProvider = Provider<String>(
  (ref) => _apiOrigin(ref.watch(appConfigProvider).baseUrl),
);
