import 'package:flutter/foundation.dart';

import 'package:str_mobile/core/config/branding_defaults.dart';

/// Brand configuration fetched from `GET /config/branding`.
///
/// Mirrors `libs/common/src/config/branding.config.ts`. Never nullable —
/// missing fields fall back to [BrandingDefaults].
@immutable
class Branding {
  const Branding({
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

  factory Branding.fallback() => const Branding(
        name: BrandingDefaults.name,
        slug: BrandingDefaults.slug,
        tagline: BrandingDefaults.tagline,
        description: BrandingDefaults.description,
        phone: BrandingDefaults.phone,
        email: BrandingDefaults.email,
        supportEmail: BrandingDefaults.supportEmail,
        supportPhone: BrandingDefaults.supportPhone,
        domain: BrandingDefaults.domain,
        url: BrandingDefaults.url,
        deepLinkScheme: BrandingDefaults.deepLinkScheme,
        companyName: BrandingDefaults.companyName,
        inn: BrandingDefaults.inn,
        smsSenderName: BrandingDefaults.smsSenderName,
      );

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
}
