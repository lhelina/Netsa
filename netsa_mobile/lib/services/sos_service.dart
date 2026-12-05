import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../models/demo_contact.dart';
import '../models/sos_models.dart';

abstract class SosService {
  Stream<SosDispatchResult> get dispatchEvents;

  Future<SosLocalSnapshot> loadLocalState();
  Future<void> saveContacts(List<DemoContact> contacts);
  Future<void> saveConfig(SosConfig config);
  Future<void> saveLanguage(String language);
  Future<SosPermissionStatus> getStatus();
  Future<SosPermissionStatus> requestPermissions();
  Future<SosPermissionStatus> requestBackgroundLocationPermission();
  Future<bool> startProtectionService();
  Future<bool> stopProtectionService();
  Future<bool> openOverlaySettings();
  Future<bool> openAccessibilitySettings();
  Future<bool> openSystemEmergencySosSettings();
  Future<bool> launchLockScreenPad();
  Future<SosDispatchResult> triggerSos({
    required String triggerSource,
    required List<DemoContact> contacts,
    required SosConfig config,
  });

  void dispose();
}

class MethodChannelSosService implements SosService {
  MethodChannelSosService({
    MethodChannel? channel,
    EventChannel? eventChannel,
    bool? isSupportedPlatform,
  }) : _channel = channel ?? const MethodChannel('com.example.netsa_mobile/sos'),
       _eventChannel =
           eventChannel ?? const EventChannel('com.example.netsa_mobile/sos_events'),
       _isSupportedPlatform =
           isSupportedPlatform ?? (!kIsWeb && Platform.isAndroid);

  final MethodChannel _channel;
  final EventChannel _eventChannel;
  final bool _isSupportedPlatform;
  Stream<SosDispatchResult>? _cachedStream;

  @override
  Stream<SosDispatchResult> get dispatchEvents {
    if (!_isSupportedPlatform) {
      return const Stream<SosDispatchResult>.empty();
    }
    _cachedStream ??= _eventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map(
          (event) =>
              SosDispatchResult.fromMap(Map<String, dynamic>.from(event as Map)),
        )
        .handleError((_) {});
    return _cachedStream!;
  }

  @override
  Future<SosLocalSnapshot> loadLocalState() async {
    if (!_isSupportedPlatform) {
      return const SosLocalSnapshot(
        contacts: [],
        config: SosConfig(),
        status: SosPermissionStatus(),
      );
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('loadLocalState');
      if (raw == null) {
        return const SosLocalSnapshot(
          contacts: [],
          config: SosConfig(),
          status: SosPermissionStatus(),
        );
      }
      final contactsRaw = (raw['contactsJson'] as String?) ?? '';
      final configRaw = raw['config'] is Map
          ? Map<String, dynamic>.from(raw['config'] as Map)
          : <String, dynamic>{};
      final statusRaw = raw['status'] is Map
          ? Map<String, dynamic>.from(raw['status'] as Map)
          : <String, dynamic>{};
      final lastRaw = raw['lastDispatch'] is Map
          ? Map<String, dynamic>.from(raw['lastDispatch'] as Map)
          : null;
      final savedLanguage = (raw['language'] as String?) ?? 'English';
      return SosLocalSnapshot(
        contacts: decodeContactsJson(contactsRaw),
        config: SosConfig.fromJson(configRaw),
        status: SosPermissionStatus.fromMap(statusRaw),
        lastDispatch: lastRaw == null ? null : SosDispatchResult.fromMap(lastRaw),
        language: savedLanguage,
      );
    } on MissingPluginException {
      return const SosLocalSnapshot(
        contacts: [],
        config: SosConfig(),
        status: SosPermissionStatus(),
      );
    }
  }

  @override
  Future<void> saveContacts(List<DemoContact> contacts) async {
    if (!_isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<void>('saveContacts', {
        'contactsJson': encodeContactsJson(contacts),
      });
    } on MissingPluginException {
      // Unsupported on non-Android/test environments without platform channels.
    }
  }

  @override
  Future<void> saveConfig(SosConfig config) async {
    if (!_isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<void>('saveConfig', config.toJson());
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  @override
  Future<void> saveLanguage(String language) async {
    if (!_isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<void>('saveLanguage', {'language': language});
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }

  @override
  Future<SosPermissionStatus> getStatus() async {
    if (!_isSupportedPlatform) return const SosPermissionStatus();
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getStatus');
      return raw == null
          ? const SosPermissionStatus()
          : SosPermissionStatus.fromMap(raw);
    } on MissingPluginException {
      return const SosPermissionStatus();
    }
  }

  @override
  Future<SosPermissionStatus> requestPermissions() async {
    if (!_isSupportedPlatform) return const SosPermissionStatus();
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'requestPermissions',
      );
      return raw == null
          ? const SosPermissionStatus()
          : SosPermissionStatus.fromMap(raw);
    } on MissingPluginException {
      return const SosPermissionStatus();
    }
  }

  @override
  Future<SosPermissionStatus> requestBackgroundLocationPermission() async {
    if (!_isSupportedPlatform) return const SosPermissionStatus();
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'requestBackgroundLocation',
      );
      return raw == null
          ? const SosPermissionStatus()
          : SosPermissionStatus.fromMap(raw);
    } on MissingPluginException {
      return const SosPermissionStatus();
    }
  }

  @override
  Future<bool> startProtectionService() async {
    if (!_isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('startProtectionService')) ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> stopProtectionService() async {
    if (!_isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('stopProtectionService')) ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> openOverlaySettings() async {
    if (!_isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('openOverlaySettings')) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> openAccessibilitySettings() async {
    if (!_isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('openAccessibilitySettings')) ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> openSystemEmergencySosSettings() async {
    if (!_isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>(
            'openSystemEmergencySosSettings',
          )) ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> launchLockScreenPad() async {
    if (!_isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('launchLockScreenPad')) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<SosDispatchResult> triggerSos({
    required String triggerSource,
    required List<DemoContact> contacts,
    required SosConfig config,
  }) async {
    if (_isSupportedPlatform) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>('triggerSos', {
          'triggerSource': triggerSource,
          'contactsJson': encodeContactsJson(contacts),
          'config': config.toJson(),
        });
        if (raw != null) {
          return SosDispatchResult.fromMap(raw);
        }
      } on MissingPluginException {
        // Fall through to structured local result on unsupported platforms.
      }
    }
    return SosDispatchResult(
      triggerSource: triggerSource,
      timestampIso: DateTime.now().toIso8601String(),
      messageBody: config.customMessage,
      recipientCount: contacts.length,
      sentCount: 0,
      statusSummary: contacts.isEmpty
          ? 'No saved emergency contacts.'
          : 'Native SMS/GPS unavailable on this platform.',
      errorMessage: 'Native Android SOS channel unavailable.',
    );
  }

  @override
  void dispose() {}
}

class InMemorySosService implements SosService {
  final _controller = StreamController<SosDispatchResult>.broadcast();
  List<DemoContact> contacts = [];
  SosConfig config = const SosConfig();
  String language = 'English';
  SosPermissionStatus status = const SosPermissionStatus(
    supported: true,
    locationGranted: true,
    smsGranted: true,
    notificationsGranted: true,
  );
  SosDispatchResult? lastDispatch;
  final List<SosDispatchResult> triggered = [];

  @override
  Stream<SosDispatchResult> get dispatchEvents => _controller.stream;

  @override
  Future<SosLocalSnapshot> loadLocalState() async => SosLocalSnapshot(
    contacts: List.of(contacts),
    config: config,
    status: status,
    lastDispatch: lastDispatch,
    language: language,
  );

  @override
  Future<void> saveLanguage(String language) async {
    this.language = language;
  }

  @override
  Future<void> saveContacts(List<DemoContact> contacts) async {
    this.contacts = List.of(contacts);
  }

  @override
  Future<void> saveConfig(SosConfig config) async {
    this.config = config;
  }

  @override
  Future<SosPermissionStatus> getStatus() async => status;

  @override
  Future<SosPermissionStatus> requestPermissions() async {
    status = SosPermissionStatus(
      supported: true,
      locationGranted: true,
      backgroundLocationGranted: status.backgroundLocationGranted,
      smsGranted: true,
      notificationsGranted: true,
      overlayGranted: status.overlayGranted,
      accessibilityEnabled: status.accessibilityEnabled,
      protectionServiceRunning: status.protectionServiceRunning,
    );
    return status;
  }

  @override
  Future<SosPermissionStatus> requestBackgroundLocationPermission() async {
    status = SosPermissionStatus(
      supported: true,
      locationGranted: true,
      backgroundLocationGranted: true,
      smsGranted: status.smsGranted,
      notificationsGranted: status.notificationsGranted,
      overlayGranted: status.overlayGranted,
      accessibilityEnabled: status.accessibilityEnabled,
      protectionServiceRunning: status.protectionServiceRunning,
    );
    return status;
  }

  @override
  Future<bool> startProtectionService() async {
    status = SosPermissionStatus(
      supported: status.supported,
      locationGranted: status.locationGranted,
      smsGranted: status.smsGranted,
      notificationsGranted: status.notificationsGranted,
      overlayGranted: status.overlayGranted,
      accessibilityEnabled: status.accessibilityEnabled,
      protectionServiceRunning: true,
    );
    config = config.copyWith(protectionActive: true);
    return true;
  }

  @override
  Future<bool> stopProtectionService() async {
    status = SosPermissionStatus(
      supported: status.supported,
      locationGranted: status.locationGranted,
      smsGranted: status.smsGranted,
      notificationsGranted: status.notificationsGranted,
      overlayGranted: status.overlayGranted,
      accessibilityEnabled: status.accessibilityEnabled,
      protectionServiceRunning: false,
    );
    config = config.copyWith(protectionActive: false);
    return true;
  }

  @override
  Future<bool> openOverlaySettings() async => true;

  @override
  Future<bool> openAccessibilitySettings() async => true;

  @override
  Future<bool> openSystemEmergencySosSettings() async => true;

  @override
  Future<bool> launchLockScreenPad() async => true;

  @override
  Future<SosDispatchResult> triggerSos({
    required String triggerSource,
    required List<DemoContact> contacts,
    required SosConfig config,
  }) async {
    final mapsUrl = config.includeLocation
        ? 'https://maps.google.com/?q=9.032000,38.746900'
        : null;
    final body = mapsUrl == null
        ? config.customMessage
        : '${config.customMessage} $mapsUrl';
    final result = SosDispatchResult(
      triggerSource: triggerSource,
      timestampIso: DateTime.now().toIso8601String(),
      messageBody: body,
      recipientCount: contacts.length,
      sentCount: contacts.length,
      statusSummary: contacts.isEmpty
          ? 'No saved emergency contacts.'
          : 'Sent SMS to ${contacts.length} contact(s).',
      latitude: config.includeLocation ? 9.032 : null,
      longitude: config.includeLocation ? 38.7469 : null,
      mapsUrl: mapsUrl,
    );
    lastDispatch = result;
    triggered.add(result);
    _controller.add(result);
    return result;
  }

  @override
  void dispose() {
    _controller.close();
  }
}
