import 'package:cloud_firestore/cloud_firestore.dart';
import '../../shared/models/user_model.dart';
import '../../shared/models/fall_event_model.dart';

class CaregiverService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<UserModel?> findPatientByPairingCode(String code) async {
    final query =
        await _firestore
            .collection('users')
            .where('pairingCode', isEqualTo: code.toUpperCase().trim())
            .get();
    if (query.docs.isEmpty) return null;
    return UserModel.fromFirestore(query.docs.first);
  }

  Future<void> linkToPatient(String patientId, String caregiverId) async {
    await _firestore.collection('patient_caregiver_links').add({
      'patientId': patientId,
      'caregiverId': caregiverId,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> unlinkFromPatient(String patientId, String caregiverId) async {
    final query =
        await _firestore
            .collection('patient_caregiver_links')
            .where('patientId', isEqualTo: patientId)
            .where('caregiverId', isEqualTo: caregiverId)
            .get();
    for (final doc in query.docs) {
      await doc.reference.delete();
    }
  }

  Stream<List<UserModel>> getLinkedCaregivers(String patientId) {
    return _firestore
        .collection('patient_caregiver_links')
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .asyncMap((snapshot) async {
          if (snapshot.docs.isEmpty) return [];
          final caregiverIds =
              snapshot.docs
                  .map((link) => link.data()['caregiverId'] as String?)
                  .whereType<String>()
                  .where((id) => id.isNotEmpty)
                  .toList();

          if (caregiverIds.isEmpty) return [];
          final usersSnapshot =
              await _firestore
                  .collection('users')
                  .where(FieldPath.documentId, whereIn: caregiverIds)
                  .get();
          return usersSnapshot.docs
              .map((doc) => UserModel.fromFirestore(doc))
              .toList();
        });
  }

  Stream<List<UserModel>> getLinkedPatients(String caregiverId) {
    return _firestore
        .collection('patient_caregiver_links')
        .where('caregiverId', isEqualTo: caregiverId)
        .snapshots()
        .asyncMap((snapshot) async {
          if (snapshot.docs.isEmpty) return [];
          final patientIds =
              snapshot.docs
                  .map((link) => link.data()['patientId'] as String?)
                  .whereType<String>()
                  .where((id) => id.isNotEmpty)
                  .toList();

          if (patientIds.isEmpty) return [];
          final usersSnapshot =
              await _firestore
                  .collection('users')
                  .where(FieldPath.documentId, whereIn: patientIds)
                  .get();
          return usersSnapshot.docs
              .map((doc) => UserModel.fromFirestore(doc))
              .toList();
        });
  }

  Stream<List<FallEventModel>> getPatientFallEvents(String patientId) {
    return _firestore
        .collection('fall_events')
        .where('patientId', isEqualTo: patientId)
        .snapshots()
        .map((snapshot) {
          final events =
              snapshot.docs
                  .map((doc) => FallEventModel.fromFirestore(doc))
                  .toList();
          events.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          return events;
        });
  }

  Future<void> writeFallEvent(FallEventModel event) async {
    await _firestore
        .collection('fall_events')
        .doc(event.eventId)
        .set(event.toMap());
  }

  Future<void> dismissFallEvent(String eventId) async {
    await _firestore.collection('fall_events').doc(eventId).update({
      'dismissedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<bool> isPatientMonitoring(String patientId) {
    return _firestore
        .collection('patients_status')
        .doc(patientId)
        .snapshots()
        .map((doc) {
          if (!doc.exists) return false;
          final data = doc.data();
          if (data == null || data['isMonitoring'] != true) return false;
          final lastUpdate = (data['lastUpdate'] as dynamic)?.toDate();
          if (lastUpdate == null) return true;
          final elapsed = DateTime.now().difference(lastUpdate);
          return elapsed.inMinutes < 2;
        });
  }

  Future<void> updatePatientStatus(String patientId, bool isMonitoring) async {
    await _firestore.collection('patients_status').doc(patientId).set({
      'isMonitoring': isMonitoring,
      'lastUpdate': FieldValue.serverTimestamp(),
    });
  }
}
