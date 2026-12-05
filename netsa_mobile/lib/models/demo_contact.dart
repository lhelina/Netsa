class DemoContact {
  const DemoContact({
    required this.name,
    required this.phone,
    this.id,
    this.relationship,
    this.isPrimary = false,
    this.isVerified = false,
  });

  factory DemoContact.fromJson(Map<String, dynamic> json) => DemoContact(
    id: json['id'] as String?,
    name: json['contact_name'] as String,
    phone: json['phone_number'] as String,
    relationship: json['relationship'] as String?,
    isPrimary: (json['is_primary'] as bool?) ?? false,
    isVerified: (json['is_verified'] as bool?) ?? false,
  );

  final String? id;
  final String name;
  final String phone;
  final String? relationship;
  final bool isPrimary;
  final bool isVerified;
}
