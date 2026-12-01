import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_exception.dart';

// Offline, Firestore queues a write and its Future waits for the server.
// After this time we tell the user it is saved on the phone and will sync.
const Duration kWriteTimeout = Duration(seconds: 10);

/// Runs a Firestore write. Returns true when the server confirmed it, false
/// when it is only queued on the phone. Throws [AppException] on errors.
Future<bool> guardWrite(Future<Object?> Function() action) async {
  try {
    await action().timeout(kWriteTimeout);
    return true;
  } on TimeoutException {
    return false;
  } on AppException {
    rethrow;
  } on FirebaseException catch (e) {
    throw AppException(firestoreMessage(e));
  } catch (_) {
    throw const AppException('Something went wrong. Please try again.');
  }
}

String firestoreMessage(FirebaseException e) {
  switch (e.code) {
    case 'permission-denied':
      return 'Permission denied. Check your Firestore security rules.';
    case 'unavailable':
      return 'The server is unreachable. Check your internet connection.';
    case 'not-found':
      return 'This record no longer exists.';
    case 'deadline-exceeded':
      return 'The request took too long. Please try again.';
    default:
      return 'Database error (${e.code}). Please try again.';
  }
}
