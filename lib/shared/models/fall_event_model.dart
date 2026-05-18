import 'package:cloud_firestore/cloud_firestore.dart';

class FallEventModel {
  final String eventId;
  final String patientId;
  final String patientName;
  final DateTime timestamp;
  final String severity;
  final bool notificationSent;
  final bool isSimulated;
  final String? location;
  final DateTime? dismissedAt;

  const FallEventModel({
    required this.eventId,
    required this.patientId,
    required this.patientName,
    required this.timestamp,
    this.severity = 'high',
    this.notificationSent = false,
    this.isSimulated = false,
    this.location,
    this.dismissedAt,
  });

  bool get isDismissed => dismissedAt != null;

  factory FallEventModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return FallEventModel(
      eventId: doc.id,
      patientId: data['patientId'] ?? '',
      patientName: data['patientName'] ?? '',
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      severity: data['severity'] ?? 'high',
      notificationSent: data['notificationSent'] ?? false,
      isSimulated: data['isSimulated'] ?? false,
      location: data['location'],
      dismissedAt: (data['dismissedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'patientId': patientId,
      'patientName': patientName,
      'timestamp': Timestamp.fromDate(timestamp),
      'severity': severity,
      'notificationSent': notificationSent,
      'isSimulated': isSimulated,
      if (location != null) 'location': location,
      if (dismissedAt != null) 'dismissedAt': Timestamp.fromDate(dismissedAt!),
    };
  }

  String get timeString {
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String get dateString {
    return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
  }
}
