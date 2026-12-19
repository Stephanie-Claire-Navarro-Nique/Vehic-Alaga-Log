import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/reminder_rule.dart';
import '../utils/app_constants.dart';
import '../utils/app_exception.dart';
import '../utils/firestore_guard.dart';

/// Cloud Firestore calls for the `reminder_rules` collection.
/// Every rule carries the `userId` of its owner.
class ReminderService {
  ReminderService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection(AppConstants.rulesCollection);

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('Please log in again.');
    }
    return user.uid;
  }

  Stream<List<ReminderRule>> watchForVehicle(String vehicleId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(<ReminderRule>[]);
    return _collection
        .where('userId', isEqualTo: uid)
        .where('vehicleId', isEqualTo: vehicleId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(ReminderRule.fromDoc).toList());
  }

  /// The rules of all the owner's vehicles (used for notifications).
  Stream<List<ReminderRule>> watchAll() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(<ReminderRule>[]);
    return _collection.where('userId', isEqualTo: uid).snapshots().map(
        (snapshot) => snapshot.docs.map(ReminderRule.fromDoc).toList());
  }

  Future<bool> create(ReminderRule rule) =>
      guardWrite(() => _collection.add({...rule.toMap(), 'userId': _uid}));

  Future<bool> update(ReminderRule rule) =>
      guardWrite(() => _collection.doc(rule.id).update(rule.toMap()));

  Future<bool> delete(String id) =>
      guardWrite(() => _collection.doc(id).delete());

  /// Copies the starter rules of a vehicle type to a vehicle in one batch.
  Future<bool> addTemplates(String vehicleId, String vehicleType) {
    return guardWrite(() {
      final uid = _uid;
      final batch = _db.batch();
      for (final t in AppConstants.templatesFor(vehicleType)) {
        batch.set(_collection.doc(), {
          ...ReminderRule(
            vehicleId: vehicleId,
            serviceName: t.name,
            intervalKm: t.km,
            intervalMonths: t.months,
          ).toMap(),
          'userId': uid,
        });
      }
      return batch.commit();
    });
  }
}
