class DemoReferral {
  DemoReferral({
    required this.type,
    required this.message,
    this.status = 'Demo pending',
  });

  final String type;
  final String message;
  String status;
}
