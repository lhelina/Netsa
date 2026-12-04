class DemoReferral {
  DemoReferral({
    required this.type,
    required this.message,
    this.status = 'Demo pending',
    this.id,
    this.providerId,
    this.providerName,
    this.contactName,
    this.contactEmail,
    this.contactPhoneNumber,
    this.createdAt,
  });

  factory DemoReferral.fromJson(Map<String, dynamic> json) => DemoReferral(
    id: json['id'] as String?,
    providerId: json['provider_id'] as String?,
    type: json['service_type'] as String,
    message: (json['optional_message'] as String?) ?? '',
    status: json['status'] as String,
    contactName: json['contact_name'] as String?,
    contactEmail: json['contact_email'] as String?,
    contactPhoneNumber: json['contact_phone_number'] as String?,
    createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
  );

  final String? id;
  final String? providerId;
  final String? providerName;
  final String type;
  final String message;
  final String? contactName;
  final String? contactEmail;
  final String? contactPhoneNumber;
  final DateTime? createdAt;
  String status;
}

class OrganizationDashboardData {
  const OrganizationDashboardData({
    required this.totalReferrals,
    required this.pendingReferrals,
    required this.acknowledgedReferrals,
    required this.referrals,
  });

  factory OrganizationDashboardData.fromJson(Map<String, dynamic> json) =>
      OrganizationDashboardData(
        totalReferrals: (json['total_referrals'] as num?)?.toInt() ?? 0,
        pendingReferrals: (json['pending_referrals'] as num?)?.toInt() ?? 0,
        acknowledgedReferrals:
            (json['acknowledged_referrals'] as num?)?.toInt() ?? 0,
        referrals: (json['referrals'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(DemoReferral.fromJson)
            .toList(),
      );

  final int totalReferrals;
  final int pendingReferrals;
  final int acknowledgedReferrals;
  final List<DemoReferral> referrals;
}
