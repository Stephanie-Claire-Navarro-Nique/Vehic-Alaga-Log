import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../logic/recovery_crypto.dart';
import '../utils/app_exception.dart';
import '../utils/firestore_guard.dart';

/// Keeps the "Forgot password" vault of each username in Cloud Firestore
/// (collection `recovery_vaults`, one document per username). It holds only
/// the question id and a locked copy of the password, never the answer.
/// See `logic/recovery_crypto.dart` for how it works.
class RecoveryService {
  RecoveryService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const String collection = 'recovery_vaults';

  DocumentReference<Map<String, dynamic>> _doc(String username) =>
      _db.collection(collection).doc(username.trim().toLowerCase());

  /// The vault of this username, or null if there is none. Always asks the
  /// server, so an old copy kept on the phone is never used.
  Future<RecoveryVault?> load(String username) async {
    try {
      final snapshot = await _doc(username)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 15));
      return RecoveryVault.tryParse(snapshot.data());
    } on TimeoutException {
      throw const AppException(
          'The server took too long to answer. Please try again.');
    } on FirebaseException catch (e) {
      throw AppException(firestoreMessage(e));
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
    }
  }

  /// Locks [password] with [answer] and saves it for [username]. The owner
  /// must be logged in as that username (the security rules check this).
  Future<void> save({
    required String username,
    required String questionId,
    required String answer,
    required String password,
  }) async {
    try {
      final vault = await compute(_seal, <String, String>{
        'questionId': questionId,
        'answer': answer,
        'password': password,
      });
      await _doc(username)
          .set({...vault, 'updatedAt': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AppException(
          'The server took too long to answer. Please try again.');
    } on FirebaseException catch (e) {
      throw AppException(firestoreMessage(e));
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
    }
  }

  /// Opens [vault] with [answer]. Returns the password, or null when the
  /// answer is wrong. The slow key stretching runs off the main thread.
  Future<String?> open(RecoveryVault vault, String answer) =>
      compute(_open, <String, Object?>{
        'vault': vault.toMap(),
        'answer': answer,
      });
}

// Runs in a background isolate and returns plain data (a map).
Map<String, Object?> _seal(Map<String, String> args) => sealPassword(
      questionId: args['questionId']!,
      answer: args['answer']!,
      password: args['password']!,
    ).toMap();

String? _open(Map<String, Object?> args) {
  final vault = RecoveryVault.tryParse(
      Map<String, dynamic>.from(args['vault']! as Map));
  if (vault == null) return null;
  return openPassword(vault, args['answer']! as String);
}
