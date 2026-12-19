import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/service_record.dart';
import '../utils/app_constants.dart';
import '../utils/app_exception.dart';
import '../utils/firestore_guard.dart';

/// Cloud Firestore calls for the `service_records` collection (CRUD).
/// Every record carries the `userId` of its owner, so each account only
/// sees its own data (the Firestore rules check the same field).
class ServiceRecordService {
  ServiceRecordService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection(AppConstants.recordsCollection);

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('Please log in again.');
    }
    return user.uid;
  }

  // READ: a live list for one vehicle, newest first. Sorted here, so no
  // composite Firestore index is needed.
  Stream<List<ServiceRecord>> watchForVehicle(String vehicleId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(<ServiceRecord>[]);
    return _collection
        .where('userId', isEqualTo: uid)
        .where('vehicleId', isEqualTo: vehicleId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map(ServiceRecord.fromDoc).toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    });
  }

  /// The records of all the owner's vehicles (used for notifications).
  Stream<List<ServiceRecord>> watchAll() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(<ServiceRecord>[]);
    return _collection.where('userId', isEqualTo: uid).snapshots().map(
        (snapshot) => snapshot.docs.map(ServiceRecord.fromDoc).toList());
  }

  /// A new id, made on the phone. A photo that waits for the internet uses
  /// it to find its entry later.
  String newId() => _collection.doc().id;

  // CREATE ([id] only when the caller made it with [newId])
  Future<bool> create(ServiceRecord record, {String? id}) {
    final ref = id == null ? _collection.doc() : _collection.doc(id);
    return guardWrite(() => ref.set({
          ...record.toMap(),
          'userId': _uid,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }));
  }

  // UPDATE
  Future<bool> update(ServiceRecord record) {
    final id = record.id;
    if (id == null) {
      throw const AppException('This record has no id and cannot be updated.');
    }
    return guardWrite(() => _collection.doc(id).update({
          ...record.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        }));
  }

  // DELETE
  Future<bool> delete(String id) {
    return guardWrite(() => _collection.doc(id).delete());
  }
}
