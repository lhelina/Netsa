import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

class VoiceBridgeEvent {
  const VoiceBridgeEvent({
    required this.type,
    this.text = '',
    this.mode = '',
    this.path = '',
    this.message = '',
    this.db = 0.0,
    this.canFallbackToRecorder = false,
  });

  factory VoiceBridgeEvent.fromMap(Map<String, dynamic> map) => VoiceBridgeEvent(
    type: (map['type'] as String?) ?? '',
    text: (map['text'] as String?) ?? '',
    mode: (map['mode'] as String?) ?? '',
    path: (map['path'] as String?) ?? '',
    message: (map['message'] as String?) ?? '',
    db: (map['db'] as num?)?.toDouble() ?? 0.0,
    canFallbackToRecorder: (map['canFallbackToRecorder'] as bool?) ?? false,
  );

  final String type;
  final String text;
  final String mode;
  final String path;
  final String message;
  final double db;
  final bool canFallbackToRecorder;
}

abstract class VoiceService {
  Stream<VoiceBridgeEvent> get events;

  Future<bool> hasMicPermission();
  Future<bool> requestMicPermission();
  Future<Map<String, dynamic>> startListening({
    required String language,
    bool preferRecorder = false,
  });
  Future<Map<String, dynamic>> stopListening();
  Future<void> cancelListening();
  Future<void> speakText({required String text, required String language});
  Future<void> playAudioUrl(String url);
  Future<void> stopSpeaking();
  void dispose();
}

class MethodChannelVoiceService implements VoiceService {
  MethodChannelVoiceService({
    MethodChannel? channel,
    EventChannel? eventChannel,
    bool? isSupportedPlatform,
  }) : _channel = channel ?? const MethodChannel('com.example.netsa_mobile/voice'),
       _eventChannel =
           eventChannel ?? const EventChannel('com.example.netsa_mobile/voice_events'),
       _isSupportedPlatform =
           isSupportedPlatform ?? (!kIsWeb && Platform.isAndroid);

  final MethodChannel _channel;
  final EventChannel _eventChannel;
  final bool _isSupportedPlatform;
  Stream<VoiceBridgeEvent>? _cachedStream;

  @override
  Stream<VoiceBridgeEvent> get events {
    if (!_isSupportedPlatform) {
      return const Stream<VoiceBridgeEvent>.empty();
    }
    _cachedStream ??= _eventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map(
          (event) =>
              VoiceBridgeEvent.fromMap(Map<String, dynamic>.from(event as Map)),
        )
        .handleError((_) {});
    return _cachedStream!;
  }

  @override
  Future<bool> hasMicPermission() async {
    if (!_isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('hasMicPermission')) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> requestMicPermission() async {
    if (!_isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('requestMicPermission')) ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<Map<String, dynamic>> startListening({
    required String language,
    bool preferRecorder = false,
  }) async {
    if (!_isSupportedPlatform) {
      return {'started': false, 'error': 'Voice input is available on Android.'};
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'startListening',
        {'language': language, 'preferRecorder': preferRecorder},
      );
      return raw ?? {'started': false};
    } on MissingPluginException {
      return {'started': false, 'error': 'Voice input is unavailable here.'};
    }
  }

  @override
  Future<Map<String, dynamic>> stopListening() async {
    if (!_isSupportedPlatform) return {'stopped': false};
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('stopListening');
      return raw ?? {'stopped': false};
    } on MissingPluginException {
      return {'stopped': false};
    }
  }

  @override
  Future<void> cancelListening() async {
    if (!_isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<void>('cancelListening');
    } on MissingPluginException {
      // Ignore in test environments.
    }
  }

  @override
  Future<void> speakText({required String text, required String language}) async {
    if (!_isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<void>('speakText', {
        'text': text,
        'language': language,
      });
    } on MissingPluginException {
      // Ignore in test environments.
    }
  }

  @override
  Future<void> playAudioUrl(String url) async {
    if (!_isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<void>('playAudioUrl', {'url': url});
    } on MissingPluginException {
      // Ignore in test environments.
    }
  }

  @override
  Future<void> stopSpeaking() async {
    if (!_isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<void>('stopSpeaking');
    } on MissingPluginException {
      // Ignore in test environments.
    }
  }

  @override
  void dispose() {}
}
