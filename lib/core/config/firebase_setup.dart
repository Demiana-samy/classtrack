import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:classtrack/firebase_options.dart';

/// `flutter run --dart-define=USE_EMULATOR=true` runs the whole backend
/// (Auth, Firestore, Cloud Functions) on this laptop with the Firebase
/// Emulator Suite: free, no Blaze plan, no Firebase login needed.
const bool useEmulator = bool.fromEnvironment('USE_EMULATOR');

/// Must match `firebase emulators:start --project demo-classtrack`.
/// A `demo-` project id tells Firebase it is local only.
const String emulatorProjectId = 'demo-classtrack';

/// On a phone, `localhost` is the phone itself, so it needs the laptop's IP.
/// The web app runs on the laptop, so it never asks.
bool get needsServerAddress => useEmulator && !kIsWeb;

const _emulatorOptions = FirebaseOptions(
      // Not a real key. Cloud Functions on Android only checks the shape: A + 38 characters.
      apiKey: 'Ademo-classtrack-local-emulator-only-xx',
      appId: kIsWeb
          ? '1:000000000000:web:0000000000000000'
          : '1:000000000000:android:0000000000000000',
      messagingSenderId: '000000000000',
      projectId: emulatorProjectId,
      authDomain: '$emulatorProjectId.firebaseapp.com',
      storageBucket: '$emulatorProjectId.appspot.com',
    );

/// [emulatorHost] is only used with [useEmulator].
Future<void> initFirebase({String emulatorHost = 'localhost'}) async {
  if (!useEmulator) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    return;
  }
  await Firebase.initializeApp(options: _emulatorOptions);
  await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
  FirebaseFunctions.instance.useFunctionsEmulator(emulatorHost, 5001);
}
