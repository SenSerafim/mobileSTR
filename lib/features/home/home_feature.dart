/// Barrel for the home feature.
///
/// Other features (router, deep links) import `home_feature.dart` to reach
/// the page widget and shared providers. The redesigned implementation lives
/// in `presentation/pages/home_feature_page.dart`.
library;

export 'data/datasources/content_remote_datasource.dart'
    show ContentRemoteDatasource, contentRemoteDatasourceProvider;
export 'data/providers.dart';
export 'domain/entities/category_preview.dart';
export 'domain/entities/home_banner.dart';
export 'domain/entities/home_public_review.dart';
export 'domain/entities/home_story.dart';
export 'presentation/pages/home_feature_page.dart';
