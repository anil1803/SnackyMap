import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

FirebaseOptions firebaseOptionsFromEnv() {
  final apiKey = dotenv.env['FIREBASE_API_KEY'];
  final authDomain = dotenv.env['FIREBASE_AUTH_DOMAIN'];
  final projectId = dotenv.env['FIREBASE_PROJECT_ID'];
  final storageBucket = dotenv.env['FIREBASE_STORAGE_BUCKET'];
  final messagingSenderId = dotenv.env['FIREBASE_MESSAGING_SENDER_ID'];
  final appId = dotenv.env['FIREBASE_APP_ID'];

  if (apiKey == null ||
      projectId == null ||
      storageBucket == null ||
      messagingSenderId == null ||
      appId == null) {
    throw StateError(
      'Missing Firebase env config. Create a file named "env" next to pubspec.yaml (see env.example).',
    );
  }

  // For web you typically need authDomain; native apps ignore it.
  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    storageBucket: storageBucket,
    authDomain: authDomain,
  );
}
