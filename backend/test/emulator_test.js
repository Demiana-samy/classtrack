// Runs the Vercel handlers against the local Firebase emulators.
// node test/emulator_test.js   (emulators must be running)
process.env.FIRESTORE_EMULATOR_HOST ||= "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= "127.0.0.1:9099";
const assert = require("assert");
const { admin, db } = require("../lib/firebase");

function call(name, data, token) {
  const handler = require(`../api/${name}`);
  return new Promise((resolve) => {
    const res = {
      statusCode: 200, headers: {},
      setHeader(k, v) { this.headers[k] = v; },
      status(c) { this.statusCode = c; return this; },
      json(b) { resolve({ status: this.statusCode, body: b }); },
    };
    handler({ method: "POST", headers: token ? { authorization: `Bearer ${token}` } : {}, body: { data } }, res);
  });
}

async function idToken(uid) {
  const custom = await admin.auth().createCustomToken(uid);
  const r = await fetch(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=demo`, {
    method: "POST", headers: { "content-type": "application/json" },
    body: JSON.stringify({ token: custom, returnSecureToken: true }),
  });
  return (await r.json()).idToken;
}

(async () => {
  const t = `vt${Date.now()}`, s = `vs${Date.now()}`;
  await db.doc(`users/${s}`).set({ role: "student" });
  const cls = await db.collection("classes").add({ name: "Vercel test", teacherID: t, joinCode: `V${Date.now() % 1e6}` });
  const code = (await cls.get()).data().joinCode;
  const [tt, st] = [await idToken(t), await idToken(s)];

  let r = await call("startSession", { classId: cls.id }, null);
  assert.equal(r.body.error.code, "unauthenticated");

  r = await call("joinClass", { code }, st);
  assert.equal(r.status, 200); assert.equal(r.body.result.classId, cls.id);

  const questions = Array.from({ length: 5 }, (_, i) => ({ text: `Q${i}`, options: ["a", "b", "c", "d"], correctIndex: i % 4 }));
  r = await call("startSession", { classId: cls.id, mode: "quiz", latitude: 30, longitude: 31, radius: 100, questions }, tt);
  assert.equal(r.status, 200, JSON.stringify(r.body));
  const sessionId = r.body.result.sessionId;

  r = await call("startSession", { classId: cls.id, mode: "punch_in", latitude: 30, longitude: 31, radius: 100 }, tt);
  assert.equal(r.body.error.code, "already-exists");

  r = await call("submitAttendance", { sessionId, latitude: 30.0001, longitude: 31, answers: [0, 1, 2, 3, 3] }, st);
  assert.equal(r.body.result.accepted, true); assert.equal(r.body.result.quizScore, 4);

  r = await call("submitAttendance", { sessionId, latitude: 30.0001, longitude: 31, answers: [0, 1, 2, 3, 0] }, st);
  assert.equal(r.body.result.reason, "already_attended");
  console.log("ALL BACKEND TESTS PASSED");
  process.exit(0);
})().catch((e) => { console.error(e); process.exit(1); });
