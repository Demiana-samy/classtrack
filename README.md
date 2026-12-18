# ClassTrack

Location-verified attendance and quiz app. Flutter + Firebase (Auth, Firestore, Cloud Functions).
Course: Mobile Programming, Level 2, Dr. Amany.

A teacher opens a 2-minute session. Only students physically inside the allowed radius can be recorded as present.
**All validation runs on the server** (Cloud Function), never only on the phone.

## Current status
**Assignment 2 is in.** On top of the working app (16 screens, Mode 1 + Mode 2, server validation) the app now has:

- **Clean MVVM + Repository layers**: `domain` (entities, repository interfaces, pure logic), `data` (Firebase implementations), `presentation` (screens + ViewModels). See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).
- **Animations**: implicit (`AnimatedContainer` PUNCH IN button, `AnimatedSwitcher` session banner, counters, staggered lists) and explicit (`AnimationController` + `Tween` countdown ring, shake on rejection).
- **AI feature**: on-device QR scan of the class join code with ML Kit (`mobile_scanner`); teachers show the QR from the class.
- **Security**: mock-GPS attempts rejected by the server, least-privilege permissions, HTTPS only, no backups.
- **Tests**: 77 unit / ViewModel / widget tests with hand-written fake repositories (`flutter test --coverage`), plus Firestore rules tests.
- **Profile screen** with the name and student ID (use it for report screenshots).

After pulling: `cd functions && npm install && cd .. && firebase deploy --only functions` (the mock-GPS check is new).

## Screen ownership

Fill names when the team is assigned.

| # | Screen | Owner role | Name |
|---|--------|------------|------|
| 1 | Splash | Leader | |
| 2 | Login | Leader | |
| 3 | Register | Leader | |
| 4 | Teacher Home | Member 1 | |
| 5 | Create Class | Member 1 | |
| 6 | Class Details | Member 1 | |
| 7 | Start Session | Leader | |
| 8 | Quiz Builder | Member 3 | |
| 9 | Live Dashboard | Member 1 | |
| 10 | Session Results | Member 3 | |
| 11 | Student Home | Member 2 | |
| 12 | Join Class | Member 2 | |
| 13 | Active Session | Leader | |
| 14 | Quiz | Member 2 | |
| 15 | Result | Leader | |
| 16 | Attendance History | Member 2 | |

## Architecture
MVVM + Repository with three layers per feature. Full explanation, class diagram and the FR/NFR table: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

```
lib/
  main.dart
  core/
    animations/      shake, pulse, fade-slide-in, animated count
    constants/       2-minute duration, collection names, roles, modes
    di/injection.dart  the only place that picks Firebase (app) or fakes (tests)
    error/           AppFailure + Firebase error mapping
    router/  theme/  utils/  widgets/ (countdown_ring, primary_button, ...)
  features/<auth | classes | attendance | quiz>/
    domain/          entities/, repositories/ (interfaces), logic/ (pure rules)
    data/            repositories/ (Firebase, Geolocator), models/ (Firestore mapping)
    presentation/    screens/, widgets/, viewmodels/
functions/index.js   Cloud Functions (all attendance validation)
firestore.rules      security rules
test/                unit/, viewmodels/, widgets/, fakes/
```
Dependency direction: `Screen -> ViewModel -> Repository interface <- Firebase repository`. Screens never touch Firebase.

## Run locally (free, any laptop, no Blaze plan)

The whole backend (Auth, Firestore, Cloud Functions) runs on the laptop with the
Firebase Emulator Suite, and the app opens in Chrome. No Firebase login and no credit card.

**Install once:** [Flutter](https://docs.flutter.dev/get-started/install), [Node.js 20+](https://nodejs.org),
[Java 21+](https://adoptium.net) (the Firestore emulator needs it; Android Studio's bundled Java also works),
and Google Chrome.

**Run (Windows):** double-click `run.bat`, or from the project folder:

```
run.bat
```

It installs the Firebase CLI and the Functions packages if missing, opens the emulators in a
second window, then starts the app in Chrome. Close the emulator window with Ctrl+C to keep the
data: accounts and classes are saved in `emulator-data/` and loaded next time.

**Run by hand (any OS):**

```
npm --prefix functions install
firebase emulators:start --project demo-classtrack      # terminal 1
flutter run -d chrome --dart-define=USE_EMULATOR=true   # terminal 2
```

In VS Code, pick **ClassTrack (Chrome + local emulators)** in Run and Debug and press F5
(start the emulators first). Emulator UI (users, data, function logs): http://localhost:4000

Notes: without `USE_EMULATOR=true` the app uses the real Firebase project. Scheduled
functions (auto-closing expired sessions) do not fire in the emulator; sessions are still
checked against their expiry time on the server. QR scanning needs a phone camera.

## Test on an Android phone (APK)

The APK talks to the backend running on the laptop, so both must be on the **same Wi-Fi**.

1. Download `classtrack-apk` from the latest successful **Android APK** run in the repo's
   Actions tab (GitHub login needed), unzip it, and install `app-release.apk` on the phone.
2. Start `run.bat` on the laptop. It prints the laptop's IP address.
3. Open the app and type that IP. It is remembered until the laptop's IP changes.

If it cannot connect, allow Node.js and Java in Windows Firewall for the current network
type, and avoid guest or university Wi-Fi that blocks devices from seeing each other
(use a phone hotspot instead). The emulators are open to everyone on that network while
`run.bat` is running, so use test accounts only.

## Setup (every team member)
1. Install Flutter, Android Studio, Node.js 20, Firebase CLI (`npm i -g firebase-tools`).
2. `git clone <repo-url> && cd classtrack && flutter pub get`
3. Ask the leader to add you to the Firebase project. If `firebase_options.dart` is still a placeholder, wait for the leader to run `flutterfire configure` and commit the generated files.
4. `flutter run` on a **real phone** (GPS on, location permission allowed).

## Setup (leader, once)
`firebase_options.dart` is still a **placeholder**. Do this on your machine (needs your Firebase account — the repo cannot fake it):

```bash
dart pub global activate flutterfire_cli
firebase login
firebase use --add                 # choose / create the team project
flutterfire configure              # Android + iOS; commit firebase_options.dart,
                                   # android/app/google-services.json,
                                   # ios/Runner/GoogleService-Info.plist
cd functions && npm install && cd ..
firebase deploy --only firestore:rules,firestore:indexes,functions
```

Then in Firebase console:

1. Authentication → Sign-in method → enable **Email/Password**
2. Create a **Firestore** database (production mode is fine; rules are in the repo)
3. Cloud Functions need the **Blaze** plan (free quota is enough)

Optional: `dart run flutter_launcher_icons` if launcher icons need regenerating.

## Firestore schema
- `users`: name, email, role, studentID
- `classes`: name, teacherID, semester, joinCode
- `enrollments` (id `classId_studentId`): classID, studentID, joinedAt (created only by the `joinClass` function)
- `attendance_sessions`: classID, teacherID, mode, latitude, longitude, radius, startTime, expiryTime, status
  - `questions/{0..4}`: order, text, options (no answers)
  - `private/answers`: correct (server only)
- `attendance_records` (id `sessionId_studentId`): sessionID, studentID, classID, teacherID, timestamp, latitude, longitude, distance, status, quizScore, locationVerified, quizSubmitted

## Validation order (submitAttendance)
session active -> student enrolled -> GPS present -> (quiz) score on server -> not already present -> not mock GPS -> distance <= radius -> write record.
The "not already present" check and the write run in one transaction, so a double tap still gives one record.

## Cloud Functions
| Function | Who | What |
|---|---|---|
| `startSession` | teacher | creates the 2-minute session (+ quiz questions and a private answer key) |
| `submitAttendance` | student | runs the validation above and writes the attendance record |
| `joinClass` | student | checks the join code and creates the enrollment |
| `closeExpiredSessions` | scheduler | marks expired sessions `closed` every minute |
| `markAbsentees` | trigger | when a session becomes `closed`, writes `absent` records for enrolled students with no record |

## Security rules (summary)
- Clients never write `attendance_sessions` (except a teacher closing their own early), `attendance_records`, or `enrollments`.
- A class is readable only by its teacher and enrolled students (join codes stay private).
- Attendance records (they contain GPS) are readable only by that student or that session's teacher. Queries must filter on `studentID` or `teacherID`.
- Quiz answers live in `private/answers`, which no client can read.
- Positions flagged as mock locations are rejected (`mock_location`) and the record is marked `mockLocation: true`.

## Team
| Name | ID | Contribution |
|---|---|---|
| | | |

## Demo
Link: _add after recording (Mode 1 + Mode 2 end to end)_
