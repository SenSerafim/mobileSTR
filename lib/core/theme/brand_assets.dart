/// Centralised asset paths for the «Доктор Строй» brandbook kit.
///
/// Source: Choice Studio, 2nd iteration, 17.04.2026.
/// Raw kit: `/Users/serafim/SyncEgor/design/assets/`.
///
/// Rule: no widget reaches for a string like `'assets/brand/...'`. Always
/// import this file and use the typed constants so that renames, additions,
/// or format migrations (PNG → WebP) happen in one place.
library;

class BrandAssets {
  const BrandAssets._();
}

// ─── Logos ─────────────────────────────────────────────────────────────
class BrandLogos {
  const BrandLogos._();

  // App icons — raster (used for native launcher & hi-fidelity hero)
  static const String appIconYellow = 'assets/brand/logos/appicon_yellow.png';
  static const String appIconYellowTransparent =
      'assets/brand/logos/appicon_yellow_transparent.png';
  static const String appIconBlack = 'assets/brand/logos/appicon_black.png';
  static const String appIconBlackTransparent =
      'assets/brand/logos/appicon_black_transparent_bg.png';

  // App icons — vector (prefer for in-app usage, scalable & tintable)
  static const String appIconYellowSvg =
      'assets/brand/logos/svg/appicon_yellow.svg';
  static const String appIconYellowOnBlackSvg =
      'assets/brand/logos/svg/appicon_yellow_on_black.svg';
  static const String appIconBlackSvg =
      'assets/brand/logos/svg/appicon_black.svg';
  static const String appIconBlackOnWhiteSvg =
      'assets/brand/logos/svg/appicon_black_on_white.svg';

  // Wordmarks — only transparent variants (colour comes from background).
  static const String wordmark1LineWhite =
      'assets/brand/logos/logo_1line_white_transparent.png';
  static const String wordmark1LineBlack =
      'assets/brand/logos/logo_1line_black_transparent.png';
  static const String wordmark2LineWhite =
      'assets/brand/logos/logo_2line_white_transparent.png';
  static const String wordmark2LineBlack =
      'assets/brand/logos/logo_2line_black_transparent.png';

  // Hero wordmark (large, for splash/onboarding covers).
  static const String heroWhiteOnBlack =
      'assets/brand/logos/logo_hero_white_on_black.png';
  static const String heroWhiteTransparent =
      'assets/brand/logos/logo_hero_white_transparent.png';
}

// ─── UI icon set (18 icons) ────────────────────────────────────────────
class BrandIcons {
  const BrandIcons._();

  static const String heart = 'assets/brand/icons/ui/icon_heart.svg';
  static const String star = 'assets/brand/icons/ui/icon_star.svg';
  static const String basketDelete =
      'assets/brand/icons/ui/icon_basket_delete.svg';
  static const String document = 'assets/brand/icons/ui/icon_document.svg';
  static const String person = 'assets/brand/icons/ui/icon_person.svg';
  static const String chat = 'assets/brand/icons/ui/icon_chat.svg';
  static const String home = 'assets/brand/icons/ui/icon_home.svg';
  static const String shop = 'assets/brand/icons/ui/icon_shop.svg';
  static const String search = 'assets/brand/icons/ui/icon_search.svg';
  static const String truck = 'assets/brand/icons/ui/icon_truck.svg';
  static const String lightning = 'assets/brand/icons/ui/icon_lightning.svg';
  static const String plusCircle =
      'assets/brand/icons/ui/icon_plus_circle.svg';
  static const String pipeSnake = 'assets/brand/icons/ui/icon_pipe_snake.svg';
  static const String cleaningBrush =
      'assets/brand/icons/ui/icon_cleaning_brush.svg';
  static const String bucket = 'assets/brand/icons/ui/icon_bucket.svg';
  static const String drill = 'assets/brand/icons/ui/icon_drill.svg';
  static const String paintRoller =
      'assets/brand/icons/ui/icon_paint_roller.svg';
  static const String screwdriver =
      'assets/brand/icons/ui/icon_screwdriver.svg';
}

// ─── Service icons (4 categories) ──────────────────────────────────────
class BrandServiceIcons {
  const BrandServiceIcons._();

  static const String electrician =
      'assets/brand/icons/services/service_electrician.svg';
  static const String handyman =
      'assets/brand/icons/services/service_handyman.svg';
  static const String plumber =
      'assets/brand/icons/services/service_plumber.svg';
  static const String cleaning =
      'assets/brand/icons/services/service_cleaning.svg';
}

// ─── Mascot (hammer-shaped «Й» mark, 3 emotions × 2 backgrounds) ───────
class BrandMascots {
  const BrandMascots._();

  static const String happy = 'assets/brand/mascot/mascot_happy.png';
  static const String happyOnYellow =
      'assets/brand/mascot/mascot_happy_on_yellow.png';
  static const String neutral = 'assets/brand/mascot/mascot_neutral.png';
  static const String neutralOnYellow =
      'assets/brand/mascot/mascot_neutral_on_yellow.png';
  static const String angry = 'assets/brand/mascot/mascot_angry.png';
  static const String angryOnYellow =
      'assets/brand/mascot/mascot_angry_on_yellow.png';
}

// ─── Photography (5 hero/casus scenes) ─────────────────────────────────
class BrandPhotos {
  const BrandPhotos._();

  /// Master portrait on blue→beige gradient (hero of «не знаете какого
  /// мастера вызвать?» block).
  static const String masterPortrait =
      'assets/brand/images/photos/photo_specialist_master_portrait.png';

  /// Casus scenes (для hero-жёлтой карточки «Починил бы сам, да…»).
  static const String scenePipeBurst =
      'assets/brand/images/photos/photo_broken_pipe_scene.png';
  static const String scenePipeBurstAlt =
      'assets/brand/images/photos/photo_broken_pipe_alt.png';
  static const String sceneOutletBroken =
      'assets/brand/images/photos/photo_broken_outlet.png';
  static const String sceneElectricalHazard =
      'assets/brand/images/photos/photo_person_electrical_hazard.png';
  static const String sceneMessyKids =
      'assets/brand/images/photos/photo_messy_kids_scene.png';
  static const String scenePersonStuckWall =
      'assets/brand/images/photos/photo_person_stuck_wall.png';
  static const String sceneWorkerHiRes =
      'assets/brand/images/photos/photo_worker_scene_hires.png';
  static const String mascotIllustration =
      'assets/brand/images/photos/photo_mascot_illustration.png';
  static const String skyBackground =
      'assets/brand/images/photos/photo_sky_background_4k.png';
}

// ─── Category covers (4 photos on brand blue→beige gradient) ───────────
class BrandCategoryCovers {
  const BrandCategoryCovers._();

  /// Masonry block photo — used as «Материалы» cover.
  static const String materials =
      'assets/brand/images/ui_screens/ui_screen_variant_a.png';

  /// Yellow rubber glove — used as «Товары» cover.
  static const String goods =
      'assets/brand/images/ui_screens/ui_screen_variant_b.png';

  /// Yellow hard-hat — used as «Аренда» cover.
  static const String rentals =
      'assets/brand/images/ui_screens/ui_screen_variant_c.png';

  /// Pliers photo — used as «Инструмент» cover.
  static const String tools =
      'assets/brand/images/ui_screens/ui_screen_variant_d.png';

  /// Full mockup of main screen (for reference / hero banner fallback).
  static const String mainMockup =
      'assets/brand/images/ui_screens/ui_screen_main.png';
}

// ─── Catalog tile photos (home 2×2 grid decorations) ──────────────────
class BrandCatalogTilePhotos {
  const BrandCatalogTilePhotos._();

  /// Concrete cinder block on the brand blue gradient — anchors the
  /// «Стройматериалы» tile. Reused from `BrandCategoryCovers.materials`
  /// because it's the proper brand-native cover for materials, while
  /// the mockup's `cat_block.png` (a yellow glove) reads as cleaning,
  /// not building, and clashed with the yellow icon disc.
  static const String materials =
      'assets/brand/images/ui_screens/ui_screen_variant_a.png';

  /// White-helmet master holding blueprints — «Аренда техники» tile.
  /// Imported from the design mockup (`cat_helmet.png`). Sits on a
  /// graphite plate, blue shirt + white hat pop against the dark.
  static const String equipment =
      'assets/brand/images/photos/catalog/tile_equipment_helmet.png';

  /// Senior master portrait (denim shirt, blueprints) — «Мастера»
  /// tile. From mockup (`master3_gradient.png`).
  static const String masters =
      'assets/brand/images/photos/catalog/tile_masters_portrait.png';

  /// Pliers / wrench on the brand blue gradient — «Инструмент» tile.
  /// Reused from `BrandCategoryCovers.tools`, same reason as
  /// materials: a real tool reads better than a man-with-helmet
  /// stand-in for the «Инструмент» category.
  static const String tools =
      'assets/brand/images/ui_screens/ui_screen_variant_d.png';
}

// ─── Branded SVG buttons & plaques ─────────────────────────────────────
class BrandButtonArt {
  const BrandButtonArt._();

  static const String primaryYellow =
      'assets/brand/buttons/button_primary_yellow.svg';
  static const String primaryBlack =
      'assets/brand/buttons/button_primary_black.svg';
  static const String primaryYellowTilted =
      'assets/brand/buttons/button_primary_yellow_tilted.svg';

  static const String statusOrderAccepted =
      'assets/brand/buttons/status_order_accepted.svg';
  static const String statusMasterFound =
      'assets/brand/buttons/status_master_found.svg';
  static const String statusAlmostThere =
      'assets/brand/buttons/status_almost_there.svg';
  static const String statusInProgress =
      'assets/brand/buttons/status_in_progress.svg';
  static const String statusCompleted =
      'assets/brand/buttons/status_completed.svg';

  static const String plaqueBranded =
      'assets/brand/buttons/plaque_branded.svg';
  static const String plaqueBrandedYellow =
      'assets/brand/buttons/plaque_branded_yellow.svg';
}
