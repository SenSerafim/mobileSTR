import 'package:flutter/foundation.dart';

@immutable
class HomePublicReview {
  const HomePublicReview({
    required this.id,
    required this.rating,
    required this.createdAt,
    this.text,
    this.author,
    this.masterName,
  });

  factory HomePublicReview.fromJson(Map<String, dynamic> json) =>
      HomePublicReview(
        id: json['id'] as String,
        rating: (json['rating'] as num?)?.toDouble() ?? 0,
        createdAt:
            DateTime.tryParse((json['createdAt'] ?? '') as String) ??
                DateTime.now(),
        text: json['text'] as String?,
        author: json['author'] as String?,
        masterName: json['masterName'] as String?,
      );

  final String id;
  final double rating;
  final DateTime createdAt;
  final String? text;
  final String? author;
  final String? masterName;
}
