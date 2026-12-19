import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/vehicle_document.dart';
import '../utils/app_exception.dart';
import '../utils/firestore_guard.dart';

/// Cloud Firestore calls for the `documents` collection (CRUD).
/// Every document carries the `userId` of its owner.
class DocumentService {
  DocumentService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  static const String collectionName = 'documents';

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

  // READ: a live list of all the owner's documents, the soonest expiry first.
  // Sorted here, so no composite Firestore index is needed.
  Stream<List<VehicleDocument>> watchAll() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(<VehicleDocument>[]);
    return _collection
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map(VehicleDocument.fromDoc).toList();
      list.sort((a, b) => a.expiresOn.compareTo(b.expiresOn));
      return list;
    });
  }

  /// A new id, made on the phone. A photo that waits for the internet uses
  /// it to find its entry later.
  String newId() => _collection.doc().id;

  // CREATE ([id] only when the caller made it with [newId])
  Future<bool> create(VehicleDocument document, {String? id}) {
    final ref = id == null ? _collection.doc() : _collection.doc(id);
    return guardWrite(() => ref.set({
          ...document.toMap(),
          'userId': _uid,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }));
  }

  // UPDATE
  Future<bool> update(VehicleDocument document) {
    final id = document.id;
    if (id == null) {
      throw const AppException('This document has no id and cannot be updated.');
    }
    return guardWrite(() => _collection.doc(id).update({
          ...document.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        }));
  }

  // DELETE
  Future<bool> delete(String id) {
    return guardWrite(() => _collection.doc(id).delete());
  }
}
