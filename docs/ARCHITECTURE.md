# ClassTrack architecture (MVVM + Repository, clean layers)

This file explains how the code is organised and where every assignment
requirement lives. It is the source for report section **R1**.

## 1. The three layers

Each feature (`auth`, `classes`, `attendance`, `quiz`) has the same three folders.
Arrows show who may import whom. **Nothing points up.**

```
presentation  (screens/, widgets/, viewmodels/)   Flutter widgets + ViewModels (Cubit)
      │  calls interfaces only
      ▼
domain        (entities/, repositories/, logic/)  pure Dart: no Flutter, no Firebase
      ▲  implements interfaces
      │
data          (repositories/, models/)            Firebase, Geolocator
```

| Layer | What it contains | Example |
|---|---|---|
| **domain/entities** | Plain data classes | `AttendanceSession`, `GeoPosition`, `QuizQuestion` |
| **domain/repositories** | Abstract contracts (`abstract interface class`) | `AttendanceRepository`, `LocationRepository` |
| **domain/logic** | Pure rules, unit tested | `Geo.isWithinRadius`, `JoinCode`, `SessionResults` |
| **data/models** | Firestore map <-> entity | `AttendanceSessionModel.fromMap` |
| **data/repositories** | Real implementations | `FirebaseAttendanceRepository`, `GeolocatorLocationRepository` |
| **presentation/viewmodels** | One ViewModel per screen, holds the state | `ActiveSessionViewModel` |
| **presentation/screens** | Widgets only: draw the state, forward taps | `ActiveSessionScreen` |

Rules that keep it clean:

* A screen never imports Firebase or Geolocator. It only talks to its ViewModel.
* A ViewModel receives **interfaces** in its constructor (`ActiveSessionViewModel(SessionRepository, AttendanceRepository, LocationRepository, ClassRepository)`), never `FirebaseFirestore`.
* Repositories turn every Firebase / platform error into an `AppFailure` with a readable message
  (`core/error/failures.dart`, `core/error/guard.dart`). ViewModels catch only `AppFailure`.
* `core/di/injection.dart` is the only place that knows which implementation is used:
  `setupDi()` wires Firebase, tests call `registerViewModels(...)` with fakes.

MVVM mapping: **View** = screen widget, **ViewModel** = `*ViewModel` (a `Cubit` from
`flutter_bloc`; it exposes one immutable state and the screen rebuilds with `BlocBuilder`),
**Model** = domain entities + repositories.

## 2. Class diagram (Punch-in flow)

```mermaid
classDiagram
  class ActiveSessionScreen {
    +build()
  }
  class ActiveSessionViewModel {
    -SessionRepository sessions
    -AttendanceRepository attendance
    -LocationRepository location
    -ClassRepository classes
    +init(sessionId)
    +checkLocation()
    +punchIn()
    +openQuiz()
    +submitQuiz(answers)
  }
  class ActiveSessionState {
    +AttendanceSession session
    +GeoPosition position
    +AttendanceResult result
    +bool canAct
    +double distance
  }
  class SessionRepository {
    <<interface>>
    +watchSession(id) Stream
    +fetchQuizQuestions(id)
  }
  class AttendanceRepository {
    <<interface>>
    +submit(sessionId, position, answers) AttendanceResult
  }
  class LocationRepository {
    <<interface>>
    +currentPosition() GeoPosition
  }
  class FirebaseSessionRepository
  class FirebaseAttendanceRepository
  class GeolocatorLocationRepository
  class FakeAttendanceRepository

  ActiveSessionScreen --> ActiveSessionViewModel : BlocProvider
  ActiveSessionViewModel --> ActiveSessionState : emits
  ActiveSessionViewModel --> SessionRepository
  ActiveSessionViewModel --> AttendanceRepository
  ActiveSessionViewModel --> LocationRepository
  SessionRepository <|.. FirebaseSessionRepository
  AttendanceRepository <|.. FirebaseAttendanceRepository
  AttendanceRepository <|.. FakeAttendanceRepository : tests
  LocationRepository <|.. GeolocatorLocationRepository
```

## 3. Firestore collections

| Collection | Main fields | Written by |
|---|---|---|
| `users/{uid}` | name, email, role, studentID | the user at register (role cannot change) |
| `classes/{id}` | name, teacherID, semester, joinCode | the teacher |
| `joinCodes/{code}` | classID, teacherID | the teacher, in the same write as the class |
| `enrollments/{classId_uid}` | classID, studentID, joinedAt | the student; rules compare the code in `private/join` with the class |
| `attendance_sessions/{id}` | classID, teacherID, mode, latitude, longitude, radius, startTime, expiryTime, status | the teacher of the class |
| ↳ `questions/{0..4}` | order, text, options (no answer) | the teacher, with the session; never changed later |
| ↳ `private/answers` | correct[] (students can read it only after the session) | the teacher, with the session |
| `attendance_records/{sessionId_uid}` | sessionID, studentID, classID, teacherID, timestamp, latitude, longitude, distance, status, answers, quizScore, locationVerified, quizSubmitted, mockLocation | the student, checked by the rules; `quizScore` by the teacher |

The doc id `sessionId_uid` makes "one record per student per session" a database fact.

## 4. Requirements -> code

| ID | How it is met | Where |
|---|---|---|
| FR1 | Email/password with Firebase Auth; role saved in `users`; router opens Teacher or Student home | `FirebaseAuthRepository`, `AuthViewModel`, `core/router/app_router.dart` |
| FR2 | Teacher creates a class with a 6-char code (+ QR); student joins by code or QR scan; rules check the code | `CreateClassViewModel`, `JoinClassViewModel`, `firestore.rules` `enrollments` |
| FR3 | Teacher picks mode + radius; GPS read; `startTime` is the server time and `expiryTime = start + 2 min` | `StartSessionViewModel`, `FirebaseSessionRepository.startSession` |
| FR4 | Student grants location, sees distance to teacher, taps PUNCH IN; clear result message | `ActiveSessionViewModel.checkLocation/punchIn`, `ResultScreen` |
| FR5 | 5 MCQ built in app, stored in Firestore, countdown, all 5 required, score /5 after the session | `QuizBuilderScreen`, `QuizScreen`, `QuizDraftValidator`, `QuizScorer` |
| FR6 | One record per student (doc id + rules) with time, location, distance, status, quizScore | `FirebaseAttendanceRepository.submit` |
| FR7 | Active session, enrolment, distance and single record checked on the server, whatever the app sends | `firestore.rules`, `firebase_tests/rules.test.mjs` |
| FR8 | Live list with Firestore `snapshots()` streams, results table after closing | `LiveDashboardViewModel`, `SessionResultsViewModel` |
| FR9 | No Firebase / location code in widgets; ViewModels get repositories in the constructor | this file, `core/di/injection.dart` |
| NFR1 | Animations use `vsync`; ring animates on the GPU; network/GPS calls are async with spinners | `core/animations/`, `CountdownRing` |
| NFR2 | No secret keys in the repo; HTTPS only (`usesCleartextTraffic=false`); permissions: location while in use + camera for QR | `AndroidManifest.xml`, `Info.plist` |
| NFR3 | Every error becomes an `AppFailure` message; GPS off / denied forever offer "Open settings" | `core/error/`, `LocationFailure` |
| NFR4 | Green / orange / red colours, countdown ring always visible during a session | `CountdownRing`, `ActiveSessionScreen` |

## 5. Assignment 2 features

### Animations (P5)
| Kind | Widget | Where |
|---|---|---|
| Implicit | `AnimatedContainer` turns PUNCH IN green (accepted) / red (rejected) | `active_session_screen.dart` `_ActionButton` |
| Implicit | `AnimatedSwitcher` for the "Session active" banner | Student Home, Active Session |
| Implicit | `AnimatedScale` press effect, `AnimatedSize` error card | Active Session |
| Implicit | `TweenAnimationBuilder`: counters (`AnimatedCount`), progress bar, staggered lists (`FadeSlideIn`), splash | `core/animations/` |
| Explicit | `CountdownRing`: `AnimationController(vsync)` + `Tween<double>(fraction -> 0)`, disposed | `core/widgets/countdown_ring.dart` |
| Explicit | `Shake`: controller + Tween, plays on a rejection / new error | `core/animations/shake.dart` |
| Explicit | `ScaleTransition` check mark, pulsing LIVE dot, QR scan line | `result_screen.dart`, `pulse.dart`, `scan_join_qr_screen.dart` |

### AI (P6): on-device QR join code
* Package: `mobile_scanner` (Android: Google ML Kit Barcode Scanning, bundled model, works offline; iOS: Apple Vision).
* Flow: Teacher taps **Show QR** -> QR of `classtrack://join?code=XXXXXX`. Student taps **Scan QR code instead** ->
  `ScanJoinQrScreen` decodes on the phone -> `JoinCode.fromQrPayload` checks it -> `JoinClassViewModel.joinFromQr` -> `ClassRepository.joinByCode`.
* The scan time is measured (`Stopwatch`) and shown under the result, and printed as `[AI] QR decoded on-device in N ms` for the R4 latency table.

### Tests (P7)
Run `flutter test --coverage`. Hand-written fakes are in `test/fakes/fake_repositories.dart`.
* `test/unit/`: radius incl. boundary, Haversine, session expiry, quiz validator + score, join code + QR parsing, results, history.
* `test/viewmodels/`: every main ViewModel with fake repositories (one-record rule, GPS off, offline, quiz flow, stream updates).
* `test/widgets/`: PUNCH IN shows "Outside allowed area" and turns red/green, quiz cannot be submitted before 5 answers, join by code, profile shows name/ID, live banner, live dashboard, QR sheet, countdown ring.
* `firebase_tests/rules.test.mjs`: the rules, with cheating attempts (late, far, fake distance or time, for a classmate, twice, wrong code, reading the answers).
* `integration_test/`: a full quiz session on an Android emulator (runs on GitHub before the APK is published).

### Security (P8)
| Risk | Where | Protection |
|---|---|---|
| Client-only validation | Punch-in / quiz | `firestore.rules` check every write on the server: time, enrolment, distance, one record |
| Fake (mock) GPS | Student location | A mock location is saved as rejected with `mockLocation: true`. The flag comes from the phone, so a modified phone can hide it |
| Exposed API keys | `google-services.json`, Firebase web key | No secret keys in the app; Firebase keys are identifiers protected by rules (restrict the key to the Android package + SHA-1 in Google Cloud) |
| Insecure storage | Login token, backups | Firebase Auth keeps the token in the platform keystore; `allowBackup=false`; nothing sensitive in SharedPreferences |
| Insecure network traffic | All calls | Firebase uses HTTPS/TLS; `usesCleartextTraffic=false` blocks plain HTTP |
| Quiz answer leak | Quiz questions | Answers in `private/answers`, unreadable for students until the session is over |
| Over-permission | Manifest | Location "while in use" only (no background), camera only for the QR scan |
