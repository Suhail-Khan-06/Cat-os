/// Firebase settings, supplied at build time with
/// `--dart-define-from-file=firebase.json` (see docs/FIREBASE_SETUP.md).
///
/// Nothing is hard-coded and nothing secret is committed: `firebase.json` is
/// git-ignored. (These identifiers are not credentials; access is controlled
/// by Firebase Auth and the Firestore rules, and the API key is restricted by
/// package name and signing key in the Google Cloud console.)
///
/// When any value is missing the app runs as a guest-only app: every
/// feature works, the Account screen explains that cloud sync is not set up.
abstract class FirebaseConfig {
  static const String apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String messagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');

  /// The OAuth *web* client ID that Firebase creates when Google sign-in is
  /// enabled (`client_type` 3 in google-services.json).
  static const String googleWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  static bool get isConfigured =>
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      projectId.isNotEmpty &&
      messagingSenderId.isNotEmpty;

  static bool get googleConfigured => googleWebClientId.isNotEmpty;
}
