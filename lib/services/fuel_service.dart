import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/fuel_log.dart';
import '../utils/app_exception.dart';
import '../utils/firestore_guard.dart';

/// Cloud Firestore calls for the `fuel_logs` collection (CRUD).
/// Every document carries the `userId` of its owner.
class FuelService {
  FuelService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  static const String collectionName = 'fuel_logs';

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection(collectionName);

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('Please log in again.');
    }
    return user.uid;
  }

  // READ: a live list for one vehicle, newest first. Sorted here, so no
  // composite Firestore index is needed.
  Stream<List<FuelLog>> watchForVehicle(String vehicleId) {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(<FuelLog>[]);
    return _collection
        .where('userId', isEqualTo: uid)
        .where('vehicleId', isEqualTo: vehicleId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map(FuelLog.fromDoc).toList();
      list.sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.odometer.compareTo(a.odometer);
      });
      return list;
    });
  }

  /// A new id, made on the phone. A photo that waits for the internet uses
  /// it to find its entry later.
  String newId() => _collection.doc().id;

  // CREATE ([id] only when the caller made it with [newId])
  Future<bool> create(FuelLog log, {String? id}) {
    final ref = id == null ? _collection.doc() : _collection.doc(id);
    return guardWrite(() => ref.set({
          ...log.toMap(),
          'userId': _uid,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }));
  }

  // UPDATE
  Future<bool> update(FuelLog log) {
    final id = log.id;
    if (id == null) {
      throw const AppException('This entry has no id and cannot be updated.');
    }
    return guardWrite(() => _collection.doc(id).update({
          ...log.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        }));
  }

  // DELETE
  Future<bool> delete(String id) {
    return guardWrite(() => _collection.doc(id).delete());
  }
}
