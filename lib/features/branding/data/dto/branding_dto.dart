import 'package:str_mobile/core/config/branding_defaults.dart';
import 'package:str_mobile/features/branding/domain/entities/branding.dart';

/// JSON ↔ entity mapper for `GET /config/branding`.
///
/// Each field falls back to [BrandingDefaults] when missing/null.
class BrandingDto {
  const BrandingDto({
    required this.name,
    required this.slug,
    required this.tagline,
    required this.description,
    required this.phone,
    required this.email,
    required this.supportEmail,
    required this.supportPhone,
    required this.domain,
    required this.url,
    required this.deepLinkScheme,
    required this.companyName,
    required this.inn,
    required this.smsSenderName,
  });

  factory BrandingDto.fromJson(Map<String, dynamic> json) {
    String read(String key, String fallback) {
      final value = json[key];
      if (value is String && value.isNotEmpty) return value;
      return fallback;
    }

    return BrandingDto(
      name: read('name', BrandingDefaults.name),
      slug: read('slug', BrandingDefaults.slug),
      tagline: read('tagline', BrandingDefaults.tagline),
      description: read('description', BrandingDefaults.description),
      phone: read('phone', BrandingDefaults.phone),
      email: read('email', BrandingDefaults.email),
      supportEmail: read('supportEmail', BrandingDefaults.supportEmail),
      supportPhone: read('supportPhone', BrandingDefaults.supportPhone),
      domain: read('domain', BrandingDefaults.domain),
      url: read('url', BrandingDefaults.url),
      deepLinkScheme:
          read('deepLinkScheme', BrandingDefaults.deepLinkScheme),
      companyName: read('companyName', BrandingDefaults.companyName),
      inn: read('inn', BrandingDefaults.inn),
      smsSenderName: read('smsSenderName', BrandingDefaults.smsSenderName),
    );
  }

  final String name;
  final String slug;
  final String tagline;
  final String description;
  final String phone;
  final String email;
  final String supportEmail;
  final String supportPhone;
  final String domain;
  final String url;
  final String deepLinkScheme;
  final String companyName;
  final String inn;
  final String smsSenderName;

  Branding toEntity() => Branding(
        name: name,
        slug: slug,
        tagline: tagline,
        description: description,
        phone: phone,
        email: email,
        supportEmail: supportEmail,
        supportPhone: supportPhone,
        domain: domain,
        url: url,
        deepLinkScheme: deepLinkScheme,
        companyName: companyName,
        inn: inn,
        smsSenderName: smsSenderName,
      );
}
