import 'dart:convert';

import 'demo_contact.dart';

class SosConfig {
  const SosConfig({
    this.lGestureEnabled = true,
    this.lockScreenPadEnabled = false,
    this.volumePatternEnabled = true,
    this.volumePattern = 'Down ×3',
    this.powerPatternEnabled = true,
    this.powerPressCount = 5,
    this.includeLocation = true,
    this.protectionActive = false,
    this.customMessage = 'SOS! I need urgent help. Please check my location:',
  });

  factory SosConfig.fromJson(Map<String, dynamic> json) => SosConfig(
    lGestureEnabled: (json['lGestureEnabled'] as bool?) ?? true,
    lockScreenPadEnabled: (json['lockScreenPadEnabled'] as bool?) ?? false,
    volumePatternEnabled: (json['volumePatternEnabled'] as bool?) ?? true,
    volumePattern: (json['volumePattern'] as String?) ?? 'Down ×3',
    powerPatternEnabled: (json['powerPatternEnabled'] as bool?) ?? true,
    powerPressCount: (json['powerPressCount'] as int?) ?? 5,
    includeLocation: (json['includeLocation'] as bool?) ?? true,
    protectionActive: (json['protectionActive'] as bool?) ?? false,
    customMessage:
        (json['customMessage'] as String?) ??
        'SOS! I need urgent help. Please check my location:',
  );

  final bool lGestureEnabled;
  final bool lockScreenPadEnabled;
  final bool volumePatternEnabled;
  final String volumePattern;
  final bool powerPatternEnabled;
  final int powerPressCount;
  final bool includeLocation;
  final bool protectionActive;
  final String customMessage;

  static const supportedVolumePatterns = [
    'Down ×3',
    'Up-Down-Up',
    'Any Volume ×5',
  ];

  SosConfig copyWith({
    bool? lGestureEnabled,
    bool? lockScreenPadEnabled,
    bool? volumePatternEnabled,
    String? volumePattern,
    bool? powerPatternEnabled,
    int? powerPressCount,
    bool? includeLocation,
    bool? protectionActive,
    String? customMessage,
  }) => SosConfig(
    lGestureEnabled: lGestureEnabled ?? this.lGestureEnabled,
    lockScreenPadEnabled: lockScreenPadEnabled ?? this.lockScreenPadEnabled,
    volumePatternEnabled: volumePatternEnabled ?? this.volumePatternEnabled,
    volumePattern: volumePattern ?? this.volumePattern,
    powerPatternEnabled: powerPatternEnabled ?? this.powerPatternEnabled,
    powerPressCount: powerPressCount ?? this.powerPressCount,
    includeLocation: includeLocation ?? this.includeLocation,
    protectionActive: protectionActive ?? this.protectionActive,
    customMessage: customMessage ?? this.customMessage,
  );

  Map<String, dynamic> toJson() => {
    'lGestureEnabled': lGestureEnabled,
    'lockScreenPadEnabled': lockScreenPadEnabled,
    'volumePatternEnabled': volumePatternEnabled,
    'volumePattern': volumePattern,
    'powerPatternEnabled': powerPatternEnabled,
    'powerPressCount': powerPressCount,
    'includeLocation': includeLocation,
    'protectionActive': protectionActive,
    'customMessage': customMessage,
  };
}

class SosPermissionStatus {
  const SosPermissionStatus({
    this.supported = false,
    this.locationGranted = false,
    this.backgroundLocationGranted = false,
    this.smsGranted = false,
    this.notificationsGranted = false,
    this.overlayGranted = false,
    this.accessibilityEnabled = false,
    this.protectionServiceRunning = false,
  });

  factory SosPermissionStatus.fromMap(Map<String, dynamic> map) =>
      SosPermissionStatus(
        supported: (map['supported'] as bool?) ?? false,
        locationGranted: (map['locationGranted'] as bool?) ?? false,
        backgroundLocationGranted:
            (map['backgroundLocationGranted'] as bool?) ?? false,
        smsGranted: (map['smsGranted'] as bool?) ?? false,
        notificationsGranted: (map['notificationsGranted'] as bool?) ?? false,
        overlayGranted: (map['overlayGranted'] as bool?) ?? false,
        accessibilityEnabled: (map['accessibilityEnabled'] as bool?) ?? false,
        protectionServiceRunning:
            (map['protectionServiceRunning'] as bool?) ?? false,
      );

  final bool supported;
  final bool locationGranted;
  final bool backgroundLocationGranted;
  final bool smsGranted;
  final bool notificationsGranted;
  final bool overlayGranted;
  final bool accessibilityEnabled;
  final bool protectionServiceRunning;

  bool get hasAutoSmsPermissions => locationGranted && smsGranted;
}

class SosDispatchResult {
  const SosDispatchResult({
    required this.triggerSource,
    required this.timestampIso,
    required this.messageBody,
    required this.recipientCount,
    required this.sentCount,
    required this.statusSummary,
    this.latitude,
    this.longitude,
    this.mapsUrl,
    this.usedComposerFallback = false,
    this.errorMessage,
  });

  factory SosDispatchResult.fromMap(Map<String, dynamic> map) =>
      SosDispatchResult(
        triggerSource: (map['triggerSource'] as String?) ?? 'Manual SOS',
        timestampIso: (map['timestampIso'] as String?) ?? '',
        messageBody: (map['messageBody'] as String?) ?? '',
        recipientCount: (map['recipientCount'] as int?) ?? 0,
        sentCount: (map['sentCount'] as int?) ?? 0,
        statusSummary: (map['statusSummary'] as String?) ?? '',
        latitude: (map['latitude'] as num?)?.toDouble(),
        longitude: (map['longitude'] as num?)?.toDouble(),
        mapsUrl: map['mapsUrl'] as String?,
        usedComposerFallback: (map['usedComposerFallback'] as bool?) ?? false,
        errorMessage: map['errorMessage'] as String?,
      );

  final String triggerSource;
  final String timestampIso;
  final String messageBody;
  final int recipientCount;
  final int sentCount;
  final String statusSummary;
  final double? latitude;
  final double? longitude;
  final String? mapsUrl;
  final bool usedComposerFallback;
  final String? errorMessage;

  bool get hasCoordinates => latitude != null && longitude != null;
}

class SosLocalSnapshot {
  const SosLocalSnapshot({
    required this.contacts,
    required this.config,
    required this.status,
    this.lastDispatch,
    this.language = 'English',
  });

  final List<DemoContact> contacts;
  final SosConfig config;
  final SosPermissionStatus status;
  final SosDispatchResult? lastDispatch;
  final String language;
}

String encodeContactsJson(List<DemoContact> contacts) => jsonEncode([
  for (final c in contacts)
    {
      'id': c.id,
      'contact_name': c.name,
      'phone_number': c.phone,
      'relationship': c.relationship,
      'is_primary': c.isPrimary,
      'is_verified': c.isVerified,
    },
]);

List<DemoContact> decodeContactsJson(String raw) {
  if (raw.trim().isEmpty) return const [];
  final decoded = jsonDecode(raw);
  if (decoded is! List) return const [];
  return decoded
      .whereType<Map>()
      .map((item) => DemoContact.fromJson(Map<String, dynamic>.from(item)))
      .toList();
}
