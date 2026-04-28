import 'package:flutter/foundation.dart';

@immutable
class HomeStory {
  const HomeStory({
    required this.id,
    required this.imageUrl,
    this.title,
    this.description,
    this.linkUrl,
    this.ctaText,
  });

  factory HomeStory.fromJson(Map<String, dynamic> json) => HomeStory(
        id: json['id'] as String,
        imageUrl: json['imageUrl'] as String,
        title: json['title'] as String?,
        description: json['description'] as String?,
        linkUrl: json['linkUrl'] as String?,
        ctaText: json['ctaText'] as String?,
      );

  final String id;
  final String imageUrl;
  final String? title;
  final String? description;
  final String? linkUrl;
  final String? ctaText;
}
