Future<bool> ensureGoogleMapsLoaded({required String apiKey}) async {
  // Google Maps JS is loaded by web/flutter_bootstrap.js.
  // Keep this file free of web-only imports so flutter analyze stays clean.
  return true;
}
