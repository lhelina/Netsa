import 'support_provider.dart';

class ChatReplyResult {
  const ChatReplyResult({
    required this.response,
    required this.language,
    this.requestedCategory,
    this.providers = const [],
  });

  factory ChatReplyResult.fromJson(Map<String, dynamic> json) =>
      ChatReplyResult(
        response: (json['response'] as String).trim(),
        language: (json['language'] as String?) ?? 'en',
        requestedCategory: json['requested_category'] as String?,
        providers: (json['providers'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(SupportProvider.fromJson)
            .toList(),
      );

  final String response;
  final String language;
  final String? requestedCategory;
  final List<SupportProvider> providers;
}

class ThreatAnalysisResult {
  const ThreatAnalysisResult({
    required this.classification,
    required this.explanation,
    this.supportPathways = const [],
    this.providers = const [],
    this.screeningOnly = true,
  });

  factory ThreatAnalysisResult.fromJson(Map<String, dynamic> json) =>
      ThreatAnalysisResult(
        classification: (json['classification'] as String).replaceAll('_', ' '),
        explanation: (json['explanation'] as String).trim(),
        supportPathways: (json['support_pathways'] as List? ?? const [])
            .whereType<String>()
            .toList(),
        providers: (json['providers'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(SupportProvider.fromJson)
            .toList(),
        screeningOnly: (json['screening_only'] as bool?) ?? true,
      );

  final String classification;
  final String explanation;
  final List<String> supportPathways;
  final List<SupportProvider> providers;
  final bool screeningOnly;

  String get summaryText => '$classification\n$explanation';
}

class VoiceSynthesisResult {
  const VoiceSynthesisResult({
    required this.audioUrl,
    required this.format,
    required this.voiceId,
  });

  factory VoiceSynthesisResult.fromJson(Map<String, dynamic> json) =>
      VoiceSynthesisResult(
        audioUrl: json['audio_url'] as String,
        format: (json['format'] as String?) ?? 'mp3_44100',
        voiceId: (json['voice_id'] as String?) ?? '',
      );

  final String audioUrl;
  final String format;
  final String voiceId;
}
