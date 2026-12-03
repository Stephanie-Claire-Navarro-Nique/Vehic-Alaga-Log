import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../logic/account_label.dart';
import '../utils/app_exception.dart';
import '../utils/google_config.dart';

/// Firebase Authentication with a username and password, or with Google.
///
/// Firebase signs in with an email, so a username is turned into a private
/// address behind the scenes (for example `juan` becomes
/// `juan@vehic-alaga.app`). A Google account uses its real email instead.
/// An owner can also link Google to a username account, so both ways of
/// logging in open the same data. The only file that talks to FirebaseAuth.
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  static String _toEmail(String username) =>
      '${username.trim().toLowerCase()}@$usernameDomain';

  User? get currentUser => _auth.currentUser;

  /// The name shown for the logged-in owner: the username, or the Google
  /// email (empty if nobody is logged in).
  String get username {
    final user = _auth.currentUser;
    if (user == null) return '';
    return accountLabel(email: user.email, displayName: user.displayName);
  }

  /// True when the account can log in with a password.
  bool get hasPassword => _hasProvider('password');

  /// True when the account can log in with Google.
  bool get hasGoogle => _hasProvider('google.com');

  bool _hasProvider(String id) =>
      _auth.currentUser?.providerData.any((p) => p.providerId == id) ?? false;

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

  // ---------------------------------------------------------------- Google

  static Future<void>? _googleReady;

  /// Google sign-in must be started once before it is used.
  Future<void> _initGoogle() async {
    try {
      await (_googleReady ??= GoogleSignIn.instance.initialize(
        serverClientId: googleWebClientId.isEmpty ? null : googleWebClientId,
      ));
    } catch (_) {
      _googleReady = null; // try again next time
      rethrow;
    }
  }

  /// Shows the Google account picker and turns the result into a Firebase
  /// credential.
  Future<AuthCredential> _googleCredential() async {
    await _initGoogle();
    final GoogleSignInAccount account =
        await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AppException(
          'Google did not send a sign-in token. Please try again.');
    }
    return GoogleAuthProvider.credential(idToken: idToken);
  }

  bool _wasCancelled(GoogleSignInException e) =>
      e.code == GoogleSignInExceptionCode.canceled ||
      e.code == GoogleSignInExceptionCode.interrupted;

  String _googleMessage(GoogleSignInException e) {
    if (e.code == GoogleSignInExceptionCode.clientConfigurationError ||
        e.code == GoogleSignInExceptionCode.providerConfigurationError) {
      return 'Google sign-in is not set up correctly yet. Check the SHA-1 '
          'key and the google-services.json file.';
    }
    if (e.code == GoogleSignInExceptionCode.uiUnavailable) {
      return 'Google sign-in is not available on this phone right now.';
    }
    return 'Google sign-in failed. Please try again.';
  }

  String _googleFirebaseMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'operation-not-allowed':
        return 'Google sign-in is not turned on in the Firebase console.';
      case 'account-exists-with-different-credential':
        return 'That email is already used with another way of logging in.';
      default:
        return _message(e);
    }
  }

  /// LOGIN or REGISTER with Google. A new Google account is created the first
  /// time. Returns false when the owner closed the account picker.
  Future<bool> signInWithGoogle() async {
    try {
      final credential = await _googleCredential();
      await _auth.signInWithCredential(credential);
      return true;
    } on GoogleSignInException catch (e) {
      if (_wasCancelled(e)) return false;
      throw AppException(_googleMessage(e));
    } on FirebaseAuthException catch (e) {
      throw AppException(_googleFirebaseMessage(e));
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
    }
  }

  /// LINK Google to the logged-in account, so the owner can log in with
  /// either one and keep the same data. Returns false when the owner closed
  /// the account picker.
  Future<bool> linkGoogle() async {
    final user = _auth.currentUser;
    if (user == null) throw const AppException('Please log in again.');
    try {
      final credential = await _googleCredential();
      await user.linkWithCredential(credential);
      try {
        await user.reload();
      } catch (_) {
        // The link worked; refreshing the profile is only a bonus.
      }
      return true;
    } on GoogleSignInException catch (e) {
      if (_wasCancelled(e)) return false;
      throw AppException(_googleMessage(e));
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'credential-already-in-use':
          throw const AppException(
              'That Google account is already used by another Vehic-Alaga '
              'account.');
        case 'provider-already-linked':
          throw const AppException('Google is already linked.');
        default:
          throw AppException(_googleFirebaseMessage(e));
      }
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
    }
  }

  Future<void> signOut() async {
    if (hasGoogle) {
      try {
        await _initGoogle();
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Logging out of the app matters more than logging out of Google.
      }
    }
    await _auth.signOut();
  }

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
