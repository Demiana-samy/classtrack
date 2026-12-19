# ClassTrack

Location-verified attendance and quiz app. Flutter + Firebase (Auth, Firestore), on the free plan.
Course: Mobile Programming, Level 2, Dr. Amany.

A teacher opens a 2-minute session. Only students physically inside the allowed radius can be recorded as present.
**All validation runs on the server** (Firestore security rules), never only on the phone.

## Current status
**Assignment 2 is in.** On top of the working app (16 screens, Mode 1 + Mode 2, server validation) the app now has:

- **Clean MVVM + Repository layers**: `domain` (entities, repository interfaces, pure logic), `data` (Firebase implementations), `presentation` (screens + ViewModels). See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).
- **Animations**: implicit (`AnimatedContainer` PUNCH IN button, `AnimatedSwitcher` session banner, counters, staggered lists) and explicit (`AnimationController` + `Tween` countdown ring, shake on rejection).
- **AI feature**: on-device QR scan of the class join code with ML Kit (`mobile_scanner`); teachers show the QR from the class.
- **Security**: mock-GPS attempts rejected, least-privilege permissions, HTTPS only, no backups.
- **Tests**: 94 unit / ViewModel / widget tests with hand-written fake repositories (`flutter test --coverage`), plus Firestore rules tests.
- **Class page for students**: tap a class on Student Home to see its running session or quiz and your attendance in it.
- **Excel export**: one file per class, with a row per student and a column per session. Class → Sessions → **All sessions in one Excel file**. Every export has all sessions so far. One session can also be copied as CSV.
- **Lectures**: the teacher uploads a file (up to 10 MB) or adds a link; students open it inside the class. Files are kept in Firestore because Cloud Storage needs a paid plan.
- **Needs attention**: students who missed more than 25% of the sessions, are one absence away from it, or whose quiz grades are low or dropping. The teacher sees the reasons; the student gets a friendly reminder.
- **Profile screen** with the name and student ID (use it for report screenshots).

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
firestore.rules      the backend: every attendance check runs here, on Google's servers
firebase_tests/      tests for the rules, including cheating attempts
test/                unit/, viewmodels/, widgets/, fakes/
```
Dependency direction: `Screen -> ViewModel -> Repository interface <- Firebase repository`. Screens never touch Firebase.

## Run it

The data is online (Firebase, free Spark plan), so there is nothing to start on the laptop
except the app. Everyone who runs the project shares the same online classes and accounts.

**Android phone:** install the APK. It works on any internet connection. Get `classtrack-apk`
from the latest successful **Android APK** run in the repo's Actions tab (GitHub login needed)
and unzip it. Uninstall an older ClassTrack APK first if Android refuses the update.

**Any browser, nothing to install:** https://classtrack-9367b.web.app (to update it:
`flutter build web` then `firebase deploy --only hosting --project classtrack-9367b`).

**Chrome:** install [Flutter](https://docs.flutter.dev/get-started/install) and Google Chrome, then
double-click `run.bat` (Windows) or run:

```
flutter pub get
flutter run -d chrome
```

In VS Code, pick **ClassTrack (Chrome)** in Run and Debug and press F5. QR scanning needs a phone camera.

**Offline, for development and tests:** Firebase can also run on the laptop
(needs [Node.js 20+](https://nodejs.org) and [Java 21+](https://adoptium.net)):

```
npm install -g firebase-tools
firebase emulators:start --project demo-classtrack      # terminal 1
flutter run -d chrome --dart-define=USE_EMULATOR=true   # terminal 2
```

Tests: `flutter test`, and `npm install && npm test` in `firebase_tests/` for the rules.

## Setup (every team member)
1. Install Flutter and Android Studio.
2. `git clone <repo-url> && cd classtrack && flutter pub get`
3. `flutter run` on a **real phone** (GPS on, location permission allowed).

## Setup (leader)
The Firebase project is `classtrack-9367b`: Email/Password sign-in is on and the Firestore database
exists. After changing `firestore.rules` or `firestore.indexes.json`, publish them:

```
firebase login
firebase deploy --only firestore:rules,firestore:indexes --project classtrack-9367b
```

## Firestore schema
- `users`: name, email, role, studentID
- `classes`: name, teacherID, semester, joinCode
- `joinCodes` (id = the code): classID, teacherID. Finds the class of a code and keeps codes unique
- `enrollments` (id `classId_studentId`): classID, studentID, joinedAt
  - `private/join`: the code the student typed (no client can read it)
- `attendance_sessions`: classID, teacherID, mode, latitude, longitude, radius, startTime, expiryTime, status
  - `questions/{0..4}`: order, text, options (no answers)
  - `private/answers`: correct (the teacher; students only after the session is over)
- `attendance_records` (id `sessionId_studentId`): sessionID, studentID, classID, teacherID, timestamp, latitude, longitude, distance, status, answers, quizScore, locationVerified, quizSubmitted, mockLocation

## How an attempt is validated
The app sends one `attendance_records` document. `firestore.rules` accept it only if **all** of this is true:

1. the session is active and the **server** time is less than `startTime` + 2 minutes
2. the student is enrolled, and the record is their own
3. there is no `present` record yet (the document id allows one record per student per session)
4. GPS is present, and the saved distance is the real distance, measured again by the rules
5. status `present` only if distance <= radius and the location is not a mock location
6. quiz sessions: all 5 answers are there

An attempt from too far away is saved as `rejected`, so the teacher sees it. The student may try again
while the session is open.

## Who does what
| Action | Written by | Rules check |
|---|---|---|
| Join a class | student | the code sent equals the code of the class |
| Start a session | teacher of the class | start time is the server time, radius 10-500 m, quiz has 5 questions and an answer key |
| End a session early | the same teacher | only `status` changes, and it can never be opened again |
| Submit attendance | student | the list above |
| Save the quiz score | the teacher's app, when the results are opened | after the session, only `quizScore`, 0 to 5 |
| Absent students | calculated, not stored | enrolled before the session and no record |

## Design decision: rules instead of Cloud Functions
The assignment allows either. Cloud Functions need the paid Blaze plan and a bank card; rules are free
and still run on Google's servers, so changing the app does not bypass them. What to know about this choice:

- The quiz is marked in the teacher's app from the saved answers. Students see their score in
  Attendance History after the session ends.
- The position comes from the phone's GPS. A modified phone can report a false position or hide the
  mock-location flag. This was also true with Cloud Functions: no server can see where a phone really is.

## Team
| Name | ID | Contribution |
|---|---|---|
| | | |

## Demo
Link: _add after recording (Mode 1 + Mode 2 end to end)_
