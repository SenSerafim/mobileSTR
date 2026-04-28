/// Catalog feature barrel. Re-exports the data/domain/presentation slices so
/// consumers can `import 'package:str_mobile/features/catalog/catalog_feature.dart';`
/// and access entities, providers and pages without knowing the internal
/// folder layout.
library;

export 'data/branch_providers.dart';
export 'data/datasources/catalog_remote_datasource.dart';
export 'data/offer_list_providers.dart';
export 'data/providers.dart';
export 'data/root_providers.dart';
export 'domain/entities/catalog_branch.dart';
export 'domain/entities/catalog_offer.dart';
export 'domain/entities/category.dart';
export 'domain/entities/master_specialization.dart';
export 'presentation/pages/catalog_root_page.dart';
export 'presentation/pages/category_page.dart';
export 'presentation/pages/masters_branch_page.dart';
export 'presentation/pages/masters_by_specialization_page.dart';
export 'presentation/pages/offer_detail_page.dart';
export 'presentation/pages/search_page.dart';
export 'presentation/utils/category_visual.dart';
export 'presentation/utils/plural.dart';
export 'presentation/widgets/catalog_filter_chip_row.dart';
export 'presentation/widgets/catalog_top_bar.dart';
export 'presentation/widgets/category_hero.dart';
export 'presentation/widgets/fallback_city_banner.dart';
export 'presentation/widgets/helper_cta.dart';
export 'presentation/widgets/master_card_compact.dart';
export 'presentation/widgets/offer_grid_card.dart';
export 'presentation/widgets/section_head.dart';
export 'presentation/widgets/subcategory_tile.dart';
