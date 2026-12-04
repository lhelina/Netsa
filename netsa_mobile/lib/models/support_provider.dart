class ProviderServiceItem {
  const ProviderServiceItem({
    required this.id,
    required this.category,
    required this.serviceType,
  });

  factory ProviderServiceItem.fromJson(Map<String, dynamic> json) =>
      ProviderServiceItem(
        id: json['id'] as String,
        category: json['category'] as String,
        serviceType: json['service_type'] as String,
      );

  final String id;
  final String category;
  final String serviceType;
}

class SupportProvider {
  const SupportProvider({
    required this.id,
    required this.organizationName,
    required this.organizationType,
    required this.region,
    required this.availableLanguages,
    required this.verificationStatus,
    required this.availabilityStatus,
    required this.referralEnabled,
    required this.services,
    this.description,
    this.phoneNumber,
    this.email,
    this.website,
    this.city,
    this.subCity,
    this.woreda,
    this.address,
    this.latitude,
    this.longitude,
    this.openingHours,
    this.distanceKm,
  });

  factory SupportProvider.fromJson(Map<String, dynamic> json) {
    final rawServices = json['services'];
    final rawLanguages = json['available_languages'];
    final rawHours = json['opening_hours'];
    return SupportProvider(
      id: json['id'] as String,
      organizationName: json['organization_name'] as String,
      description: json['description'] as String?,
      organizationType: json['organization_type'] as String,
      phoneNumber: json['phone_number'] as String?,
      email: json['email'] as String?,
      website: json['website'] as String?,
      region: json['region'] as String,
      city: json['city'] as String?,
      subCity: json['sub_city'] as String?,
      woreda: json['woreda'] as String?,
      address: json['address'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      availableLanguages: rawLanguages is List
          ? rawLanguages.whereType<String>().toList()
          : const [],
      openingHours: rawHours is Map<String, dynamic> ? rawHours : null,
      verificationStatus: (json['verification_status'] as String?) ?? 'VERIFIED',
      availabilityStatus: (json['availability_status'] as String?) ?? 'UNKNOWN',
      referralEnabled: (json['referral_enabled'] as bool?) ?? false,
      services: rawServices is List
          ? rawServices
              .whereType<Map<String, dynamic>>()
              .map(ProviderServiceItem.fromJson)
              .toList()
          : const [],
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
    );
  }

  final String id;
  final String organizationName;
  final String? description;
  final String organizationType;
  final String? phoneNumber;
  final String? email;
  final String? website;
  final String region;
  final String? city;
  final String? subCity;
  final String? woreda;
  final String? address;
  final double? latitude;
  final double? longitude;
  final List<String> availableLanguages;
  final Map<String, dynamic>? openingHours;
  final String verificationStatus;
  final String availabilityStatus;
  final bool referralEnabled;
  final List<ProviderServiceItem> services;
  final double? distanceKm;

  String get locationLabel {
    final parts = [
      if (subCity != null && subCity!.isNotEmpty) subCity!,
      if (city != null && city!.isNotEmpty) city!,
      region,
    ];
    return parts.join(', ');
  }
}

class SupportCategoriesResponse {
  const SupportCategoriesResponse({
    required this.categories,
    required this.regions,
  });

  factory SupportCategoriesResponse.fromJson(Map<String, dynamic> json) =>
      SupportCategoriesResponse(
        categories: (json['categories'] as List?)
                ?.whereType<String>()
                .toList() ??
            const [],
        regions: (json['regions'] as List?)?.whereType<String>().toList() ??
            const [],
      );

  final List<String> categories;
  final List<String> regions;
}
