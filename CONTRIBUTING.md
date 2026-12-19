# Contributing

## Branches
- `main` is always working. **Nobody pushes to it directly.**
- One branch per screen: `feature/<screen-name>` (e.g. `feature/teacher-home`, `feature/quiz-builder`).
- Bugs: `fix/<name>`.
- Open a **Pull Request**. Ask one teammate to review, then squash and merge.

## Daily flow
```bash
git checkout main && git pull
git checkout -b feature/my-screen
# work, commit small and often
git add .
git commit -m "feat(classes): add teacher home list"
git push -u origin feature/my-screen
# open a Pull Request
```
Before starting each day: `git pull` on `main` and merge it into your branch.

## Before every PR
```bash
flutter analyze
flutter test
```
Both must be clean. Run the screen on a real phone (GPS on for attendance).

## Commit messages
`type(scope): message`

- type: `feat`, `fix`, `docs`, `refactor`, `chore`
- scope: `auth`, `classes`, `attendance`, `quiz`, `core`

Examples: `feat(quiz): validate 5-question builder`, `fix(auth): show network error on login`.

## Who edits what
Work **only inside your feature folder** (`lib/features/<name>/`).

**Only the leader** edits:

- `lib/core/theme/app_theme.dart`
- `lib/core/router/app_router.dart` (and `app_routes.dart`)
- `lib/core/di/injection.dart`
- `lib/core/widgets/`
- `firestore.rules`

Need a shared widget, a new route, or a ViewModel registered? Ask the leader. Routes for all 16 screens are already registered — replace the **body of your screen file**, not the router.

## How to add a ViewModel
1. Put the interface you need in `features/<name>/domain/repositories/` and its Firebase version in `features/<name>/data/repositories/`.
2. Create `features/<name>/presentation/viewmodels/<screen>_view_model.dart`. It takes **interfaces** in its constructor and catches only `AppFailure`.
3. Register it in `registerViewModels` (`lib/core/di/injection.dart`):

```dart
..registerFactory(() => TeacherClassesViewModel(sl()))
```

4. In the screen: `BlocProvider(create: (_) => sl<TeacherClassesViewModel>()..init(id), child: ...)`.
5. Test it with the fakes in `test/fakes/fake_repositories.dart`.

## Code rules
1. Colors, fonts, buttons: only `AppColors` / `AppTheme` and `core/widgets`. No hardcoded colors or fonts in screens.
2. Screens never import Firebase. Screen → ViewModel → Repository interface (see `docs/ARCHITECTURE.md`).
3. Write to Firestore only from the repositories. A new write needs a rule in `firestore.rules` and a test in `firebase_tests/`.
4. Session countdown: use `expiryTime` from Firestore, not the phone clock.
5. No `print()`. Use UI error states.
6. Null-safe Dart. `const` where possible.
7. Role is chosen at register and cannot change (Firestore rules enforce this).
8. Do not commit secrets or `node_modules`. The team **does** commit `firebase_options.dart` and `google-services.json` when the leader generates them.
