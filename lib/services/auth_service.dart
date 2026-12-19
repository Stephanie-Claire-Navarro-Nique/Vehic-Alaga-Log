import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../logic/account_label.dart';
import '../logic/recovery_crypto.dart';
import '../utils/app_exception.dart';
import '../utils/google_config.dart';
import 'recovery_service.dart';

/// Firebase Authentication with a username and password, or with Google.
///
/// Firebase signs in with an email, so a username is turned into a private
/// address behind the scenes (for example `juan` becomes
/// `juan@vehic-alaga.app`). A Google account uses its real email instead.
/// An owner can also link Google to a username account, so both ways of
/// logging in open the same data. The only file that talks to FirebaseAuth.
///
/// "Forgot password" uses a recovery question picked at registration: see
/// [RecoveryService] and `logic/recovery_crypto.dart`.
class AuthService {
  AuthService({FirebaseAuth? auth, RecoveryService? recovery})
      : _auth = auth ?? FirebaseAuth.instance,
        _recovery = recovery ?? RecoveryService();

  final FirebaseAuth _auth;
  final RecoveryService _recovery;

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

  /// The profile picture link (a Cloudinary link, or the Google photo).
  /// Null when the owner has no picture yet.
  String? get photoUrl {
    final url = _auth.currentUser?.photoURL;
    return (url == null || url.isEmpty) ? null : url;
  }

  /// Saves the profile picture link on the account, so it follows the owner
  /// to every phone they log in on.
  Future<void> setPhotoUrl(String url) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('You are logged out. Please log in again.');
    }
    try {
      await user.updatePhotoURL(url);
      await user.reload();
    } on FirebaseAuthException {
      throw const AppException(
          'Could not save your profile picture. Please try again.');
    }
  }

  /// Removes the profile picture from the account (firebase_auth 7.1.0:
  /// passing null to updateProfile removes the photo link).
  Future<void> removePhoto() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppException('You are logged out. Please log in again.');
    }
    try {
      await user.updateProfile(photoURL: null);
      await user.reload();
    } on FirebaseAuthException {
      throw const AppException(
          'Could not remove your profile picture. Please try again.');
    }
  }

  bool _hasProvider(String id) =>
      _auth.currentUser?.providerData.any((p) => p.providerId == id) ?? false;

  /// True only while a new account is being created or a forgotten password
  /// is being reset. Firebase signs the owner in for a moment, so the app
  /// ignores that sign-in and stays on the login screen (no flash of the
  /// dashboard).
  static bool _registering = false;

  Stream<User?> get userStream => _auth
      .authStateChanges()
      .where((user) => !(_registering && user != null));

  /// Asks Firebase whether the logged-in account still exists.
  ///
  /// Firebase keeps a logged-in phone signed in on its own. If the account is
  /// deleted or disabled in the Firebase console, the phone would not notice
  /// until its saved login expired. This check logs the phone out right away,
  /// so the app goes back to the Log in / Create an account screen.
  /// A bad or missing connection is ignored: the owner stays logged in and the
  /// app keeps working offline.
  Future<void> checkSession() async {
    final user = _auth.currentUser;
    if (user == null || _registering) return;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      const gone = {
        'user-not-found',
        'user-disabled',
        'user-token-expired',
        'invalid-user-token',
      };
      if (gone.contains(e.code)) {
        try {
          await signOut();
        } catch (_) {
          // The login screen still opens when the sign-out is retried.
        }
      }
    } catch (_) {
      // Offline or another temporary problem: keep the owner logged in.
    }
  }

  /// REGISTER: creates the account and saves the recovery question, then signs
  /// out so the owner logs in again on the login screen to confirm. It is all
  /// or nothing: if the recovery question cannot be saved, the new account is
  /// removed again, so the username is not left half-made.
  Future<void> register(
    String username,
    String password, {
    required String questionId,
    required String answer,
  }) async {
    _registering = true;
    try {
      final created = await _auth.createUserWithEmailAndPassword(
        email: _toEmail(username),
        password: password,
      );
      try {
        await _recovery.save(
          username: username,
          questionId: questionId,
          answer: answer,
          password: password,
        );
      } catch (_) {
        try {
          await created.user?.delete();
        } catch (_) {
          // Nothing more can be done here; the owner can try again.
        }
        try {
          await _auth.signOut();
        } catch (_) {}
        rethrow;
      }
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      throw AppException(_message(e));
    } on AppException {
      rethrow;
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

  // ------------------------------------------------------- Forgot password

  static const String _noQuestion =
      'No recovery question was found for that username. Check the spelling, '
      'or register again if this account was made before the recovery '
      'question existed.';

  /// FORGOT PASSWORD, step 1: the question this username picked.
  Future<SecurityQuestion> recoveryQuestion(String username) async {
    final vault = await _recovery.load(username);
    final question = vault == null ? null : questionById(vault.questionId);
    if (question == null) throw const AppException(_noQuestion);
    return question;
  }

  /// FORGOT PASSWORD, step 2: a correct [answer] opens the vault, the app logs
  /// in once with the old password, sets [newPassword], locks the new password
  /// in a fresh vault and logs out again. The owner then logs in normally.
  ///
  /// Returns false when the password was changed but the vault could not be
  /// refreshed (for example the connection dropped); the new password works
  /// either way.
  Future<bool> resetPassword({
    required String username,
    required String answer,
    required String newPassword,
  }) async {
    final vault = await _recovery.load(username);
    if (vault == null) throw const AppException(_noQuestion);

    final oldPassword = await _recovery.open(vault, answer);
    if (oldPassword == null) {
      throw const AppException('That answer does not match. Try again.');
    }

    _registering = true;
    try {
      final UserCredential credential;
      try {
        credential = await _auth.signInWithEmailAndPassword(
          email: _toEmail(username),
          password: oldPassword,
        );
      } on FirebaseAuthException catch (e) {
        if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          throw const AppException(
              'The recovery information is out of date, so the password '
              'cannot be reset here. Log in with your latest password and '
              'use Change password in the More tab.');
        }
        rethrow;
      }
      final user = credential.user;
      if (user == null) {
        throw const AppException('Something went wrong. Please try again.');
      }
      await user.updatePassword(newPassword);

      var refreshed = true;
      try {
        await _recovery.save(
          username: username,
          questionId: vault.questionId,
          answer: answer,
          password: newPassword,
        );
      } on AppException {
        refreshed = false;
      }
      return refreshed;
    } on FirebaseAuthException catch (e) {
      throw AppException(_resetMessage(e));
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException('Something went wrong. Please try again.');
    } finally {
      // Never leave the temporary login open.
      try {
        if (_auth.currentUser != null) await _auth.signOut();
      } catch (_) {}
      _registering = false;
    }
  }

  String _resetMessage(FirebaseAuthException e) {
    if (e.code == 'weak-password') {
      return 'The new password is too weak. Use at least 8 characters.';
    }
    return _message(e);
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

  /// Asks the owner to prove who they are before a dangerous action. Uses the
  /// [password] if there is one, otherwise Google. Returns false when the
  /// Google account picker was closed.
  Future<bool> confirmIdentity([String? password]) async {
    final user = _auth.currentUser;
    if (user == null) throw const AppException('Please log in again.');
    try {
      final credential = password == null
          ? await _googleCredential()
          : EmailAuthProvider.credential(
              email: user.email!, password: password);
      await user.reauthenticateWithCredential(credential);
      return true;
    } on GoogleSignInException catch (e) {
      if (_wasCancelled(e)) return false;
      throw AppException(_googleMessage(e));
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-mismatch') {
        throw const AppException('Choose the Google account of this login.');
      }
      throw AppException(_message(e));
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
