// Plain Dart (no Flutter code): how an account is shown on screen.

/// The private address domain the app adds to every username, so that
/// `juan` becomes `juan@vehic-alaga.app` inside Firebase.
const String usernameDomain = 'vehic-alaga.app';

/// The text that names an account on screen.
///
/// - A username account shows just the username (`juan`).
/// - A Google account shows its email address.
/// - If there is no email, the display name is used.
String accountLabel({String? email, String? displayName}) {
  final mail = (email ?? '').trim();
  final suffix = '@$usernameDomain';
  if (mail.toLowerCase().endsWith(suffix)) {
    return mail.substring(0, mail.length - suffix.length);
  }
  if (mail.isNotEmpty) return mail;
  return (displayName ?? '').trim();
}
