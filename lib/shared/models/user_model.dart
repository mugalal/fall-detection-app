import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { patient, caregiver }

class UserModel {
  final String uid;
  final UserRole role;
  final String name;
  final String phone;
  final String? fcmToken;
  final String? pairingCode;
  final DateTime createdAt;

  const UserModel({
    required this.uid,
    required this.role,
    required this.name,
    required this.phone,
    this.fcmToken,
    this.pairingCode,
    required this.createdAt,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: doc.id,
      role: data['role'] == 'patient' ? UserRole.patient : UserRole.caregiver,
      name: data['name'] ?? '',
      phone: data['phone'] ?? '',
      fcmToken: data['fcmToken'],
      pairingCode: data['pairingCode'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'role': role == UserRole.patient ? 'patient' : 'caregiver',
      'name': name,
      'phone': phone,
      'fcmToken': fcmToken,
      'pairingCode': pairingCode,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  UserModel copyWith({
    String? name,
    String? phone,
    String? fcmToken,
    String? pairingCode,
  }) {
    return UserModel(
      uid: uid,
      role: role,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      fcmToken: fcmToken ?? this.fcmToken,
      pairingCode: pairingCode ?? this.pairingCode,
      createdAt: createdAt,
    );
  }
}
