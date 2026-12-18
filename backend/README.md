# ClassTrack backend on Vercel (free, no card)

Runs the three server checks the app calls: `startSession`, `submitAttendance`, `joinClass`.
Same logic as `functions/index.js`, which still runs in emulator mode (`run.bat`).

## Deploy once
1. Firebase Console → Project settings → Service accounts → **Generate new private key**.
   Keep the JSON file private. It must never be committed.
2. `npm i -g vercel`, then in this folder: `vercel login` and `vercel link`.
3. `vercel env add FIREBASE_SERVICE_ACCOUNT production` and paste the whole JSON.
4. `vercel deploy --prod`. Put the URL in `apiBaseUrl` (lib/core/backend/backend_api.dart)
   or run the app with `--dart-define=API_BASE_URL=https://<your-app>.vercel.app`.

## Test locally
With the Firebase emulators running: `node test/emulator_test.js`.
