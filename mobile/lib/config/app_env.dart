/// Compile-time configuration, injected with
///   flutter run  --dart-define-from-file=.env.json
///   flutter build ... --dart-define-from-file=.env.json
///
/// No secret belongs here: anything defined this way can be read out of the
/// app. The Groq and YarnGPT keys live on the server in `server/` (ADR-003).
abstract final class AppEnv {
  /// Address of the MaizeGuard server. Without it the app uses the built-in
  /// advice and the phone's own voice.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
}
