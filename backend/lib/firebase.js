// Firebase Admin with a service account stored in the Vercel env var
// FIREBASE_SERVICE_ACCOUNT (the whole JSON key file). Never commit the key.
// For local tests against the Firebase emulators, set FIRESTORE_EMULATOR_HOST and
// FIREBASE_AUTH_EMULATOR_HOST instead; no key is needed then.
const admin = require("firebase-admin");

if (!admin.apps.length) {
  if (process.env.FIRESTORE_EMULATOR_HOST) {
    admin.initializeApp({ projectId: process.env.GCLOUD_PROJECT || "demo-classtrack" });
  } else {
    const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
    if (!raw) throw new Error("FIREBASE_SERVICE_ACCOUNT is not set");
    admin.initializeApp({ credential: admin.credential.cert(JSON.parse(raw)) });
  }
}

module.exports = { admin, db: admin.firestore() };
