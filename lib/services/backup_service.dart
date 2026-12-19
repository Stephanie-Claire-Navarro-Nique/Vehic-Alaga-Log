import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../logic/backup_codec.dart';
import '../utils/app_exception.dart';
import '../utils/firestore_guard.dart';

/// Reads all of the owner's data from Cloud Firestore for a backup, and writes
/// a backup file's data back (restore).
class BackupService {
  BackupService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('Please log in again.');
    }
    return user.uid;
  }

  /// The owner's documents of the given collections. The `userId` is left out
  /// of the copy, so a backup can be restored into any account.
  Future<Map<String, List<BackupDoc>>> read(List<String> collections) async {
    final uid = _uid;
    final result = <String, List<BackupDoc>>{};
    try {
      for (final name in collections) {
        final snapshot =
            await _db.collection(name).where('userId', isEqualTo: uid).get();
        result[name] = [
          for (final doc in snapshot.docs)
            BackupDoc(
              // A dropdown list's id starts with the user id, so cut it off.
              name == 'choices' ? doc.id.replaceFirst('${uid}_', '') : doc.id,
              {...doc.data()}..remove('userId'),
            ),
        ];
      }
    } on FirebaseException catch (e) {
      throw AppException(firestoreMessage(e));
    }
    return result;
  }

  /// Adds the backup's data as new documents. Nothing already saved is changed,
  /// and a record that is already saved is not added again.
  Future<RestorePlan> restore(BackupFile file) async {
    final existing = await read(BackupCodec.collections);
    final plan = RestorePlanner.plan(
      file,
      uid: _uid,
      newId: (collection) => _db.collection(collection).doc().id,
      existing: existing,
    );

    try {
      const batchSize = 400; // Firestore allows 500 writes per batch.
      for (var i = 0; i < plan.writes.length; i += batchSize) {
        final batch = _db.batch();
        for (final w in plan.writes.skip(i).take(batchSize)) {
          batch.set(_db.collection(w.collection).doc(w.id), w.data);
        }
        await batch.commit().timeout(const Duration(seconds: 30));
      }
    } on TimeoutException {
      throw const AppException(
        'The restore is taking too long. Check your internet connection and '
        'try again. Some items may have been added already.',
      );
    } on FirebaseException catch (e) {
      throw AppException(firestoreMessage(e));
    }
    return plan;
  }
}
