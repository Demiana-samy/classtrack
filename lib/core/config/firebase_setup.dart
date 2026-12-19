import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:classtrack/firebase_options.dart';

/// Normal runs use the online Firebase project. Automated tests use the local
/// Firebase emulators instead: `--dart-define=USE_EMULATOR=true`.
const bool useEmulator = bool.fromEnvironment('USE_EMULATOR');

/// Must match `firebase emulators:start --project demo-classtrack`.
/// A `demo-` project id tells Firebase it is local only.
const String emulatorProjectId = 'demo-classtrack';

const _emulatorOptions = FirebaseOptions(
  // Not a real key, only the same shape: A + 38 characters.
  apiKey: 'Ademo-classtrack-local-emulator-only-xx',
  appId: kIsWeb ? '1:000000000000:web:0000000000000000' : '1:000000000000:android:0000000000000000',
  messagingSenderId: '000000000000',
  projectId: emulatorProjectId,
  authDomain: '$emulatorProjectId.firebaseapp.com',
  storageBucket: '$emulatorProjectId.appspot.com',
);

Future<void> initFirebase() async {
  if (!useEmulator) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    return;
  }
  await Firebase.initializeApp(options: _emulatorOptions);
  // 10.0.2.2 is how an Android emulator reaches the computer it runs on.
  const host = kIsWeb ? 'localhost' : '10.0.2.2';
  await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
}
