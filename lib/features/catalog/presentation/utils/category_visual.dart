import 'package:str_mobile/shared/widgets/brand/brand.dart';

/// Backend-driven categories use a fixed brand icon kit. This picks a
/// reasonable SVG per category based on slug/name keywords and falls back to
/// a neutral shop icon for anything not matched.
String categoryBrandIcon(String slug, String name) {
  final haystack = '${slug.toLowerCase()} ${name.toLowerCase()}';
  bool has(List<String> needles) => needles.any(haystack.contains);

  if (has(['электр', 'elect', 'свет', 'light', 'провод', 'лампа'])) {
    return BrandIcons.lightning;
  }
  if (has(['сантех', 'plumb', 'вода', 'труб', 'pipe', 'смесител'])) {
    return BrandIcons.pipeSnake;
  }
  if (has(['инструм', 'tool', 'дрел', 'drill', 'шурупов'])) {
    return BrandIcons.drill;
  }
  if (has(['отвёрт', 'отверт', 'screw', 'крепёж', 'крепеж'])) {
    return BrandIcons.screwdriver;
  }
  if (has(['краск', 'paint', 'малярн', 'валик', 'кист'])) {
    return BrandIcons.paintRoller;
  }
  if (has(['клин', 'clean', 'убор', 'хоз', 'щётк', 'щетк'])) {
    return BrandIcons.cleaningBrush;
  }
  if (has(['ведр', 'bucket', 'тар', 'ёмкост', 'емкост', 'контейнер'])) {
    return BrandIcons.bucket;
  }
  if (has(['доставк', 'delivery', 'транспорт', 'аренд', 'rent', 'спецтех'])) {
    return BrandIcons.truck;
  }
  if (has(['матер', 'material', 'строит', 'смесь', 'бетон', 'цемент', 'песок'])) {
    return BrandIcons.bucket;
  }
  if (has(['отдел', 'finish', 'плитк', 'tile', 'обои', 'ламинат', 'паркет'])) {
    return BrandIcons.paintRoller;
  }
  if (has(['окн', 'window', 'двер', 'door', 'фасад', 'стекл'])) {
    return BrandIcons.home;
  }
  if (has(['сад', 'garden', 'дач', 'газон', 'парник'])) {
    return BrandIcons.home;
  }
  if (has(['дом', 'home', 'быт', 'интерьер', 'мебель'])) {
    return BrandIcons.home;
  }
  return BrandIcons.shop;
}

/// Root-category tile variant — cycles through the 4 v2 styles so the
/// catalog root looks like the mockup (cool-blue, dark, warm, yellow, …).
DsCatVariant rootTileVariantForIndex(int i) {
  switch (i % 4) {
    case 0:
      return DsCatVariant.coolBlue;
    case 1:
      return DsCatVariant.dark;
    case 2:
      return DsCatVariant.warm;
    default:
      return DsCatVariant.yellow;
  }
}

/// Human-friendly "kind" hint for a category ("покупка" / "аренда" / "услуга").
/// Derived from slug + name because backend has no explicit type field.
String kickerForCategory(String slug, String name) {
  final h = '${slug.toLowerCase()} ${name.toLowerCase()}';
  if (h.contains('аренд') || h.contains('rent') || h.contains('техник')) {
    return 'аренда';
  }
  if (h.contains('мастер') || h.contains('услуг') || h.contains('service')) {
    return 'услуга';
  }
  if (h.contains('инструм') || h.contains('tool')) return 'аренда';
  return 'покупка';
}

/// Mode used by offer detail and category hero to tailor CTA and visuals.
enum CategoryMode { purchase, rentalTools, rentalEquipment, service }

CategoryMode categoryModeFromSlug(String slug, String name) {
  final h = '${slug.toLowerCase()} ${name.toLowerCase()}';
  if (h.contains('мастер') || h.contains('услуг') || h.contains('service')) {
    return CategoryMode.service;
  }
  if (h.contains('техник') || h.contains('equipment') || h.contains('экскав') ||
      h.contains('бульдоз') || h.contains('кран')) {
    return CategoryMode.rentalEquipment;
  }
  if (h.contains('аренд') || h.contains('rent') || h.contains('инструм') ||
      h.contains('tool')) {
    return CategoryMode.rentalTools;
  }
  return CategoryMode.purchase;
}

/// Hero variant chosen by category mode — the mockup uses cool-blue for
/// purchase categories, yellow for tool rental, dark for equipment rental
/// and warm/beige for the services / masters hub.
DsCatVariant heroVariantForMode(CategoryMode mode) {
  switch (mode) {
    case CategoryMode.purchase:
      return DsCatVariant.coolBlue;
    case CategoryMode.rentalTools:
      return DsCatVariant.yellow;
    case CategoryMode.rentalEquipment:
      return DsCatVariant.dark;
    case CategoryMode.service:
      return DsCatVariant.warm;
  }
}

/// Short human-readable label for the category "kind" shown in hero eyebrows
/// and sticky subtitles.
String modeLabel(CategoryMode mode) {
  switch (mode) {
    case CategoryMode.purchase:
      return 'покупка';
    case CategoryMode.rentalTools:
      return 'аренда';
    case CategoryMode.rentalEquipment:
      return 'аренда';
    case CategoryMode.service:
      return 'услуга';
  }
}

/// Enum used in the existing `_SubcategoryTile` gradient cycle.
enum DsSubVariant {
  cool,
  warm,
  violet,
  yellow,
  green,
  sand,
  dark,
  rose,
  peach,
}

DsSubVariant subVariantForIndex(int i) {
  const variants = [
    DsSubVariant.cool,
    DsSubVariant.warm,
    DsSubVariant.violet,
    DsSubVariant.yellow,
    DsSubVariant.green,
    DsSubVariant.sand,
    DsSubVariant.dark,
    DsSubVariant.rose,
    DsSubVariant.cool,
    DsSubVariant.peach,
    DsSubVariant.cool,
    DsSubVariant.peach,
  ];
  return variants[i % variants.length];
}
