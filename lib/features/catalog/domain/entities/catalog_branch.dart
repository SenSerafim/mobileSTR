import 'package:flutter/foundation.dart' show immutable;

import 'package:str_mobile/features/catalog/domain/entities/category.dart' as cat;

/// Top-level catalog directions surfaced on the catalog root and home grids.
///
/// The four kinds map onto two backends:
/// - [materials], [equipment], [tools] resolve to real catalog categories
///   (slug from `categoriesTreeProvider`); items are `CatalogOffer`.
/// - [masters] is a **virtual** branch — there is no `masters` category on
///   the backend. Subcategories are master specializations (string array
///   from `kAvailableSpecializations`); items are `MasterSummary`.
enum BranchKind { materials, equipment, tools, masters }

/// Virtual slug used in the URL `/catalog/masters` to reach the masters
/// branch. Picked because the backend seed has no real category with this
/// slug. If a real category named `masters` ever appears, it wins — see
/// `CategoryPage`'s slug interception.
const String kMastersBranchSlug = 'masters';

/// Stable slug-keyword sets used to recognise root catalog branches by their
/// admin-authored slugs. Mirrors the heuristics in
/// `lib/features/home/data/providers.dart` (materials/tools/equipment).
const Map<BranchKind, List<String>> _branchKeywords = {
  BranchKind.materials: ['stroymaterial', 'stroy', 'материал'],
  BranchKind.tools: ['arenda-instrument', 'instrument', 'tool', 'инструм'],
  BranchKind.equipment: [
    'arenda-spectehniki',
    'arenda-spetstehniki',
    'spectekhnika',
    'spetstehniki',
    'equipment',
    'спецтех',
  ],
};

/// Resolves the branch a slug belongs to. Returns `null` when the slug is
/// unrelated to the four direction tiles (e.g. a deep subcategory like
/// `cement-m500`).
BranchKind? branchKindFromSlug(String? slug) {
  if (slug == null || slug.isEmpty) return null;
  if (slug == kMastersBranchSlug) return BranchKind.masters;
  final s = slug.toLowerCase();
  for (final entry in _branchKeywords.entries) {
    for (final kw in entry.value) {
      if (s.contains(kw)) return entry.key;
    }
  }
  return null;
}

/// Walks a category tree and yields the first root that matches one of the
/// keyword sets for [kind]. Used by `BranchTilesGrid` to resolve which slug
/// to push when the user taps a tile.
cat.Category? findRootCategoryForBranch(
  List<cat.Category> tree,
  BranchKind kind,
) {
  if (kind == BranchKind.masters) return null;
  final keywords = _branchKeywords[kind] ?? const <String>[];
  for (final c in tree) {
    if (c.parentId != null) continue;
    final s = c.slug.toLowerCase();
    final n = c.name.toLowerCase();
    for (final kw in keywords) {
      if (s.contains(kw) || n.contains(kw)) return c;
    }
  }
  return null;
}

/// Static descriptors for the 4 catalog branches. Drives the visual treatment
/// (palette, kicker, hero label) and the empty-state copy in
/// `BranchEmptyState`.
@immutable
class BranchDescriptor {
  const BranchDescriptor({
    required this.kind,
    required this.number,
    required this.title,
    required this.kicker,
    required this.emptyHeadline,
  });

  final BranchKind kind;
  final String number;
  final String title;
  final String kicker;
  final String emptyHeadline;

  static const materials = BranchDescriptor(
    kind: BranchKind.materials,
    number: '01',
    title: 'Стройматериалы',
    kicker: 'покупка',
    emptyHeadline: 'Стройматериалов в этом городе пока нет',
  );

  static const equipment = BranchDescriptor(
    kind: BranchKind.equipment,
    number: '02',
    title: 'Аренда техники',
    kicker: 'аренда',
    emptyHeadline: 'Спецтехника пока не подключена',
  );

  static const masters = BranchDescriptor(
    kind: BranchKind.masters,
    number: '03',
    title: 'Мастера',
    kicker: 'услуга',
    emptyHeadline: 'Мастеров в этом городе пока нет',
  );

  static const tools = BranchDescriptor(
    kind: BranchKind.tools,
    number: '04',
    title: 'Инструмент',
    kicker: 'аренда',
    emptyHeadline: 'Инструмента в аренду пока нет',
  );

  static const all = <BranchDescriptor>[materials, equipment, masters, tools];

  static BranchDescriptor of(BranchKind kind) {
    switch (kind) {
      case BranchKind.materials:
        return materials;
      case BranchKind.equipment:
        return equipment;
      case BranchKind.masters:
        return masters;
      case BranchKind.tools:
        return tools;
    }
  }
}
