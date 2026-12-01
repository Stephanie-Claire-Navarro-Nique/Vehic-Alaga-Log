import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_exception.dart';

/// Firebase Authentication with a simple username and password.
///
/// Firebase signs in with an email, so the username is turned into a private
/// address behind the scenes (for example `juan` becomes
/// `juan@vehic-alaga.app`). No real email, verification or Google account is
/// needed. The only file that talks to FirebaseAuth.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  static const String _domain = 'vehic-alaga.app';

  static String _toEmail(String username) =>
      '${username.trim().toLowerCase()}@$_domain';

  User? get currentUser => _auth.currentUser;

  /// The username of the logged-in owner (empty if nobody is logged in).
  String get username {
    final email = _auth.currentUser?.email ?? '';
    final at = email.indexOf('@');
    return at > 0 ? email.substring(0, at) : email;
  }

  /// True only while a new account is being created. Firebase signs the new
  /// owner in by itself, so the app ignores that sign-in and stays on the
  /// login screen (no flash of the dashboard).
  static bool _registering = false;

  Stream<User?> get userStream => _auth
      .authStateChanges()
      .where((user) => !(_registering && user != null));

  /// REGISTER: creates the account, then signs out so the owner logs in
  /// again on the login screen to confirm.
  Future<void> register(String username, String password) async {
    _registering = true;
    try {
      await _auth.createUserWithEmailAndPassword(
        email: _toEmail(username),
        password: password,
      );
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e));
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
    } finally {
      _registering = false;
    }
  }

  /// LOGIN with username and password.
  Future<void> signIn(String username, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: _toEmail(username),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e));
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
    }
  }

  Future<void> signOut() => _auth.signOut();

  String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong username or password.';
      case 'email-already-in-use':
        return 'That username is already taken. Try another one.';
      case 'invalid-email':
        return 'That username is not valid.';
      case 'weak-password':
        return 'Password is too weak. Use at least 8 characters.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'network-request-failed':
        return 'No internet connection. Check your connection and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is not enabled in the Firebase console.';
      default:
        return 'Sign-in error (${e.code}). Please try again.';
    }
  }
}
