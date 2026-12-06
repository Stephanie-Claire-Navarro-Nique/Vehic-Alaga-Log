import 'package:firebase_auth/firebase_auth.dart';

import '../logic/account_label.dart';
import '../utils/app_exception.dart';
import 'recovery_service.dart';

/// Changing the password of the logged-in owner (Firebase Authentication).
/// The current password is checked first, as Firebase requires a recent login.
///
/// The recovery vault holds a locked copy of the password, so it is locked
/// again with the new password. That needs the answer to the recovery
/// question, which also lets an older account set its question for the first
/// time.
class PasswordService {
  PasswordService({FirebaseAuth? auth, RecoveryService? recovery})
      : _auth = auth ?? FirebaseAuth.instance,
        _recovery = recovery ?? RecoveryService();

  final FirebaseAuth _auth;
  final RecoveryService _recovery;

  /// Returns true when the password and the recovery vault were both saved.
  /// Returns false when the password changed but the vault could not be
  /// refreshed (the new password works either way).
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    required String questionId,
    required String answer,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const AppException('Please log in again.');
    }
    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e));
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
    }

    // Only username accounts have a vault (their email ends with our domain).
    if (!email.toLowerCase().endsWith('@$usernameDomain')) return true;
    try {
      await _recovery.save(
        username: accountLabel(email: email),
        questionId: questionId,
        answer: answer,
        password: newPassword,
      );
      return true;
    } on AppException {
      return false;
    }
  }

  String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'Your current password is wrong.';
      case 'weak-password':
        return 'The new password is too weak. Use at least 8 characters.';
      case 'requires-recent-login':
        return 'For safety, log out, log in again, then change your password.';
      case 'network-request-failed':
        return 'No internet connection. Check your connection and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      default:
        return 'Could not change the password (${e.code}). Please try again.';
    }
  }
}
