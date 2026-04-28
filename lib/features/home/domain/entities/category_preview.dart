import 'package:flutter/foundation.dart';

@immutable
class CategoryPreview {
  const CategoryPreview({
    required this.id,
    required this.name,
    required this.slug,
  });

  factory CategoryPreview.fromJson(Map<String, dynamic> json) =>
      CategoryPreview(
        id: json['id'] as String,
        name: json['name'] as String,
        slug: json['slug'] as String,
      );

  final String id;
  final String name;
  final String slug;
}
