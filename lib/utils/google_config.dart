/// OPTIONAL. Leave this empty in most cases.
///
/// Google sign-in finds its settings in android/app/google-services.json, as
/// long as that file contains a web client (`"client_type": 3`). It does once
/// Google is enabled in the Firebase console and the file is downloaded again.
///
/// Only if the app says "serverClientId must be provided on Android", paste the
/// Web client ID here. Find it in the Firebase console: Authentication, Sign-in
/// method, Google, Web SDK configuration. It ends with
/// `.apps.googleusercontent.com`.
const String googleWebClientId = '';
