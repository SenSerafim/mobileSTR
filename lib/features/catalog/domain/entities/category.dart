import 'package:flutter/foundation.dart';

/// Mirrors `CategoryEntity` from `services/catalog-service/src/entities/category.entity.ts`.
/// Backend exposes categories as a tree (root categories include flattened
/// `children` at the first nesting level).
@immutable
class Category {
  const Category({
    required this.id,
    required this.name,
    required this.slug,
    required this.sortOrder,
    this.parentId,
    this.iconId,
    this.coverUrl,
    this.children = const [],
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    final raw = json['children'];
    final children = raw is List
        ? raw
            .whereType<Map<String, dynamic>>()
            .map(Category.fromJson)
            .toList()
        : const <Category>[];
    return Category(
      id: json['id'] as String,
      name: json['name'] as String,
      slug: json['slug'] as String,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      parentId: json['parentId'] as String?,
      iconId: json['iconId'] as String?,
      coverUrl: json['coverUrl'] as String?,
      children: children,
    );
  }

  final String id;
  final String name;
  final String slug;
  final int sortOrder;
  final String? parentId;

  /// Backend hint for icon family (`CATEGORY_ICON_IDS`). Optional — we still
  /// fall back to keyword-based matching in `categoryBrandIcon` if missing.
  final String? iconId;

  /// CDN URL of a category cover photo, shown in hero sections and root tiles.
  final String? coverUrl;
  final List<Category> children;
}
