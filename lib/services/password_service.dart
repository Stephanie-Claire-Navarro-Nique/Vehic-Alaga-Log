import 'package:firebase_auth/firebase_auth.dart';

import '../logic/account_label.dart';
import '../logic/recovery_crypto.dart';
import '../utils/app_exception.dart';
import 'recovery_service.dart';

/// The password and the recovery question of the logged-in owner. They are
/// changed on separate screens, and both check the current password first, as
/// Firebase requires a recent login.
///
/// The recovery vault holds a copy of the password locked with the answer. So
/// changing the password still asks for that answer, to lock the new one.
class PasswordService {
  PasswordService({FirebaseAuth? auth, RecoveryService? recovery})
      : _auth = auth ?? FirebaseAuth.instance,
        _recovery = recovery ?? RecoveryService();

  final FirebaseAuth _auth;
  final RecoveryService _recovery;

  /// The question this account uses now, or null if it never set one.
  Future<SecurityQuestion?> currentQuestion() async {
    final vault = await _recovery.load(_username(_user()));
    return vault == null ? null : questionById(vault.questionId);
  }

  /// Changes the password and keeps the same recovery question and answer.
  /// Returns false when the password changed but the locked copy could not be
  /// refreshed (the new password works either way).
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
    required String answer,
  }) async {
    final user = _user();
    await _checkPassword(user, currentPassword);

    // Check the answer before changing anything, so a typo cannot leave the
    // recovery copy locked with a different answer.
    final vault = await _recovery.load(_username(user));
    if (vault != null && await _recovery.open(vault, answer) == null) {
      throw const AppException('That recovery answer does not match.');
    }

    try {
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e));
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
    }

    if (vault == null) return true;
    try {
      await _recovery.save(
        username: _username(user),
        questionId: vault.questionId,
        answer: answer,
        password: newPassword,
      );
      return true;
    } on AppException {
      return false;
    }
  }

  /// Saves a new recovery question and answer. The password stays the same.
  Future<void> changeRecovery({
    required String currentPassword,
    required String questionId,
    required String answer,
  }) async {
    final user = _user();
    await _checkPassword(user, currentPassword);
    await _recovery.save(
      username: _username(user),
      questionId: questionId,
      answer: answer,
      password: currentPassword,
    );
  }

  User _user() {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw const AppException('Please log in again.');
    }
    return user;
  }

  String _username(User user) => accountLabel(email: user.email!);

  Future<void> _checkPassword(User user, String password) async {
    try {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      ));
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e));
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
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
        return 'Could not save the change (${e.code}). Please try again.';
    }
  }
}
