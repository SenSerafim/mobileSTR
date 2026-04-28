import 'package:flutter_test/flutter_test.dart';
import 'package:str_mobile/shared/domain/pagination.dart';

void main() {
  group('PageMeta', () {
    test('fromJson parses ints', () {
      final meta = PageMeta.fromJson(const {
        'page': 2,
        'limit': 20,
        'total': 85,
        'totalPages': 5,
      });
      expect(meta.page, 2);
      expect(meta.limit, 20);
      expect(meta.total, 85);
      expect(meta.totalPages, 5);
    });

    test('tolerates num values (e.g. JSON doubles)', () {
      final meta = PageMeta.fromJson(const {
        'page': 1.0,
        'limit': 10.0,
        'total': 0.0,
        'totalPages': 0.0,
      });
      expect(meta.page, 1);
      expect(meta.limit, 10);
      expect(meta.total, 0);
      expect(meta.totalPages, 0);
    });

    test('hasMore reflects page vs totalPages', () {
      expect(
        const PageMeta(page: 1, limit: 10, total: 30, totalPages: 3).hasMore,
        isTrue,
      );
      expect(
        const PageMeta(page: 3, limit: 10, total: 30, totalPages: 3).hasMore,
        isFalse,
      );
    });

    test('toJson round-trip', () {
      const original = PageMeta(page: 4, limit: 15, total: 60, totalPages: 4);
      final restored = PageMeta.fromJson(original.toJson());
      expect(restored.page, original.page);
      expect(restored.limit, original.limit);
      expect(restored.total, original.total);
      expect(restored.totalPages, original.totalPages);
    });
  });

  group('Pagination', () {
    test('fromJson maps data + meta', () {
      final page = Pagination<int>.fromJson(
        const {
          'data': [1, 2, 3],
          'meta': {'page': 1, 'limit': 3, 'total': 9, 'totalPages': 3},
        },
        (e) => (e! as num).toInt(),
      );
      expect(page.data, [1, 2, 3]);
      expect(page.meta.page, 1);
      expect(page.meta.hasMore, isTrue);
    });

    test('fromJson handles missing data as empty list', () {
      final page = Pagination<String>.fromJson(
        const {
          'meta': {'page': 1, 'limit': 20, 'total': 0, 'totalPages': 0},
        },
        (e) => e.toString(),
      );
      expect(page.data, isEmpty);
      expect(page.meta.total, 0);
    });
  });
}
