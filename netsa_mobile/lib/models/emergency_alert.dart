class EmergencyAlertRecipient {
  const EmergencyAlertRecipient({
    required this.contactId,
    this.contactName,
    this.acknowledgementToken,
    this.acknowledgedAt,
  });

  final String? contactId;
  final String? contactName;
  final String? acknowledgementToken;
  final DateTime? acknowledgedAt;
}

class EmergencyAlertRecord {
  const EmergencyAlertRecord({
    required this.id,
    required this.status,
    required this.deliveryStatus,
    required this.recipients,
    this.expiresAt,
    this.createdAt,
  });

  factory EmergencyAlertRecord.fromCreateJson(Map<String, dynamic> json) {
    final rawRecipients = json['recipients'] as List? ?? const [];
    return EmergencyAlertRecord(
      id: json['alert_id'] as String,
      status: (json['status'] as String?) ?? 'CREATED_NOT_SENT',
      deliveryStatus: (json['delivery_status'] as String?) ?? 'NOT_SENT',
      expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? ''),
      recipients: rawRecipients
          .whereType<Map<String, dynamic>>()
          .map(
            (item) => EmergencyAlertRecipient(
              contactId: item['contact_id'] as String?,
              acknowledgementToken: item['acknowledgement_token'] as String?,
            ),
          )
          .toList(),
    );
  }

  factory EmergencyAlertRecord.fromDetailJson(Map<String, dynamic> json) {
    final rawRecipients = json['recipients'] as List? ?? const [];
    return EmergencyAlertRecord(
      id: json['id'] as String,
      status: (json['status'] as String?) ?? 'CREATED_NOT_SENT',
      deliveryStatus: (json['delivery_status'] as String?) ?? 'NOT_SENT',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      recipients: rawRecipients
          .whereType<Map<String, dynamic>>()
          .map(
            (item) => EmergencyAlertRecipient(
              contactId: item['contact_id'] as String?,
              contactName: item['contact_name'] as String?,
              acknowledgedAt: DateTime.tryParse(
                item['acknowledged_at'] as String? ?? '',
              ),
            ),
          )
          .toList(),
    );
  }

  final String id;
  final String status;
  final String deliveryStatus;
  final List<EmergencyAlertRecipient> recipients;
  final DateTime? expiresAt;
  final DateTime? createdAt;
}
