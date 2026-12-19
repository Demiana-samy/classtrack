// Firestore security rules tests. Run from this folder: `npm install && npm test`
// (needs Java 11+; starts the Firestore emulator). CI runs them on every PR.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Bytes, collection, deleteDoc, doc, getDoc, getDocs, orderBy, query, serverTimestamp, setDoc, Timestamp,
  updateDoc, where, writeBatch,
} from 'firebase/firestore';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-classtrack',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
  });
});

after(async () => {
  await env?.cleanup();
});

// Teacher T owns class C1 (code ABC234). Students S1 and S3 are enrolled, S2 is not.
// Sessions: X1 open punch-in, Q1 open quiz, OLD started 3 minutes ago (still "active").
const ROOM = { latitude: 30.0444, longitude: 31.2357 };
const NEAR = { latitude: 30.0446, longitude: 31.2357 }; // 22.2 m
const FAR = { latitude: 30.046, longitude: 31.2357 }; // 177.9 m
const KEY = [0, 1, 2, 3, 0];
const ago = (seconds) => Timestamp.fromMillis(Date.now() - seconds * 1000);

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/T'), { name: 'Dr. Amany', role: 'teacher' });
    await setDoc(doc(db, 'users/T2'), { name: 'Other teacher', role: 'teacher' });
    for (const s of ['S1', 'S2', 'S3']) await setDoc(doc(db, `users/${s}`), { name: s, role: 'student' });
    await setDoc(doc(db, 'classes/C1'), {
      name: 'Mobile Programming', teacherID: 'T', semester: 'Fall', joinCode: 'ABC234',
    });
    await setDoc(doc(db, 'joinCodes/ABC234'), { classID: 'C1', teacherID: 'T' });
    for (const s of ['S1', 'S3']) {
      await setDoc(doc(db, `enrollments/C1_${s}`), { classID: 'C1', studentID: s });
    }
    const base = { classID: 'C1', teacherID: 'T', radius: 50, status: 'active', ...ROOM };
    await setDoc(doc(db, 'attendance_sessions/X1'), { ...base, mode: 'punch_in', startTime: ago(20) });
    await setDoc(doc(db, 'attendance_sessions/Q1'), { ...base, mode: 'quiz', startTime: ago(20) });
    await setDoc(doc(db, 'attendance_sessions/Q1/questions/0'), { order: 0, text: 'Q', options: ['a', 'b', 'c', 'd'] });
    await setDoc(doc(db, 'attendance_sessions/Q1/private/answers'), { correct: KEY });
    await setDoc(doc(db, 'attendance_sessions/OLD'), { ...base, mode: 'quiz', startTime: ago(180) });
    await setDoc(doc(db, 'attendance_sessions/OLD/private/answers'), { correct: KEY });
    await setDoc(doc(db, 'attendance_records/OLD_S1'), {
      sessionID: 'OLD', studentID: 'S1', classID: 'C1', teacherID: 'T',
      status: 'present', quizSubmitted: true, answers: KEY, ...NEAR,
    });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();

/** What the app writes when student [uid] taps PUNCH IN. */
const attempt = (uid, session, over = {}) => ({
  sessionID: session, studentID: uid, classID: 'C1', teacherID: 'T',
  timestamp: serverTimestamp(), ...NEAR, distance: 22.2,
  status: 'present', locationVerified: true, mockLocation: false, quizSubmitted: false,
  ...over,
});
const far = { ...FAR, distance: 177.9 };
const rejected = { status: 'rejected', locationVerified: false };
const quiz = { quizSubmitted: true, answers: [0, 1, 2, 3, 3] };
const submit = (uid, session, over) =>
  setDoc(doc(as(uid), `attendance_records/${session}_${uid}`), attempt(uid, session, over));

describe('classes and join codes', () => {
  const create = (uid, id, code, teacherID = uid) => {
    const db = as(uid);
    const b = writeBatch(db);
    b.set(doc(db, `classes/${id}`), { name: 'DB', semester: 'Fall', teacherID, joinCode: code });
    b.set(doc(db, `joinCodes/${code}`), { classID: id, teacherID });
    return b.commit();
  };

  test('teacher and enrolled student can read the class', async () => {
    await assertSucceeds(getDoc(doc(as('T'), 'classes/C1')));
    await assertSucceeds(getDoc(doc(as('S1'), 'classes/C1')));
  });

  test('a student who did not join cannot read the class or list codes', async () => {
    await assertFails(getDoc(doc(as('S2'), 'classes/C1')));
    await assertFails(getDocs(query(collection(as('S2'), 'classes'), where('joinCode', '==', 'ABC234'))));
    await assertFails(getDocs(collection(as('S2'), 'joinCodes')));
    await assertFails(getDocs(query(collection(as('S2'), 'joinCodes'), where('classID', '==', 'C1'))));
  });

  test('teacher can list own classes by teacherID', async () => {
    await assertSucceeds(getDocs(query(collection(as('T'), 'classes'), where('teacherID', '==', 'T'))));
  });

  test('teacher can rename but not change owner or join code', async () => {
    await assertSucceeds(updateDoc(doc(as('T'), 'classes/C1'), { name: 'Mobile Prog 2' }));
    await assertFails(updateDoc(doc(as('T'), 'classes/C1'), { teacherID: 'S1' }));
    await assertFails(updateDoc(doc(as('T'), 'classes/C1'), { joinCode: 'ZZZ999' }));
  });

  test('only a teacher can create a class, for themselves, with a new code', async () => {
    await assertSucceeds(create('T', 'C2', 'QQQ222'));
    await assertFails(create('S1', 'C3', 'WWW333'));
    await assertFails(create('T', 'C4', 'WWW444', 'T2'));
    await assertFails(create('T2', 'C5', 'ABC234')); // code already used
    await assertFails(setDoc(doc(as('T'), 'classes/C6'), { name: 'X', teacherID: 'T', joinCode: 'WWW666' }));
    await assertFails(setDoc(doc(as('T2'), 'joinCodes/WWW777'), { classID: 'C1', teacherID: 'T2' }));
  });
});

describe('enrollments', () => {
  const join = (uid, code, { classID = 'C1', student = uid } = {}) => {
    const db = as(uid);
    const b = writeBatch(db);
    const id = `${classID}_${student}`;
    b.set(doc(db, `enrollments/${id}`), { classID, studentID: student, joinedAt: serverTimestamp() });
    if (code) b.set(doc(db, `enrollments/${id}/private/join`), { classID, code });
    return b.commit();
  };

  test('joins only with the right code', async () => {
    await assertFails(join('S2', null));
    await assertFails(join('S2', 'WRONG2'));
    await assertSucceeds(join('S2', 'ABC234'));
  });

  test('cannot enroll someone else, and a teacher cannot enroll', async () => {
    await assertFails(join('S2', 'ABC234', { student: 'S9' }));
    await assertFails(join('T2', 'ABC234'));
  });

  test('a student can leave and join again', async () => {
    await assertSucceeds(join('S2', 'ABC234'));
    await assertSucceeds(deleteDoc(doc(as('S2'), 'enrollments/C1_S2')));
    await assertSucceeds(join('S2', 'ABC234'));
  });

  test('the code a student sent is never readable', async () => {
    await assertSucceeds(join('S2', 'ABC234'));
    for (const u of ['S1', 'S2', 'T']) {
      await assertFails(getDoc(doc(as(u), 'enrollments/C1_S2/private/join')));
    }
  });
});

describe('attendance attempts', () => {
  test('inside the radius: present', async () => {
    await assertSucceeds(submit('S1', 'X1'));
  });

  test('outside the radius: only "rejected" can be written', async () => {
    await assertFails(submit('S1', 'X1', far));
    await assertFails(submit('S1', 'X1', { ...FAR, distance: 22 })); // lying about the distance
    await assertSucceeds(submit('S1', 'X1', { ...far, ...rejected }));
  });

  test('a fake distance is refused even on a rejected record', async () => {
    await assertFails(submit('S1', 'X1', { ...FAR, distance: 10, ...rejected }));
  });

  test('not enrolled: refused', async () => {
    await assertFails(submit('S2', 'X1'));
  });

  test('after 2 minutes: refused even if the session still says active', async () => {
    await assertFails(submit('S3', 'OLD', quiz));
  });

  test('after the teacher ended the session: refused', async () => {
    await assertSucceeds(updateDoc(doc(as('T'), 'attendance_sessions/X1'), { status: 'closed' }));
    await assertFails(submit('S1', 'X1'));
  });

  test('a made-up time is refused', async () => {
    await assertFails(submit('S1', 'X1', { timestamp: ago(30) }));
  });

  test('one record per student: present is final, rejected can try again', async () => {
    await assertSucceeds(submit('S1', 'X1', { ...far, ...rejected }));
    await assertSucceeds(submit('S1', 'X1'));
    await assertFails(submit('S1', 'X1'));
    await assertFails(submit('S1', 'X1', { ...far, ...rejected }));
    await assertFails(deleteDoc(doc(as('S1'), 'attendance_records/X1_S1')));
    await assertFails(setDoc(doc(as('S1'), 'attendance_records/X1_S1_again'), attempt('S1', 'X1')));
  });

  test('nobody punches in for a classmate', async () => {
    await assertFails(setDoc(doc(as('S1'), 'attendance_records/X1_S3'), attempt('S3', 'X1')));
    await assertFails(setDoc(doc(as('S1'), 'attendance_records/X1_S1'), attempt('S3', 'X1')));
    await assertFails(setDoc(doc(as('T'), 'attendance_records/X1_S3'), attempt('S3', 'X1')));
  });

  test('mock GPS can only be rejected', async () => {
    await assertFails(submit('S1', 'X1', { mockLocation: true }));
    await assertSucceeds(submit('S1', 'X1', { mockLocation: true, ...rejected }));
  });

  test('bad or missing GPS is refused', async () => {
    await assertFails(submit('S1', 'X1', { latitude: null }));
    await assertFails(submit('S1', 'X1', { latitude: 999 }));
  });

  test('quiz: present needs 5 valid answers and no self-written score', async () => {
    await assertFails(submit('S1', 'Q1'));
    await assertFails(submit('S1', 'Q1', { quizSubmitted: true, answers: [0, 1, 2] }));
    await assertFails(submit('S1', 'Q1', { quizSubmitted: true, answers: [0, 1, 2, 3, 9] }));
    await assertFails(submit('S1', 'Q1', { ...quiz, quizScore: 5 }));
    await assertFails(submit('S1', 'X1', quiz)); // not a quiz session
    await assertSucceeds(submit('S1', 'Q1', quiz));
    await assertFails(updateDoc(doc(as('S1'), 'attendance_records/Q1_S1'), { quizScore: 5 }));
  });

  test('quiz from far away is kept as rejected', async () => {
    await assertSucceeds(submit('S1', 'Q1', { ...far, ...rejected, ...quiz }));
  });

  test("only the session's teacher stores the score, when it is over, and nothing else", async () => {
    const at = 'attendance_records/OLD_S1';
    await assertFails(updateDoc(doc(as('T2'), at), { quizScore: 5 }));
    await assertFails(updateDoc(doc(as('T'), at), { quizScore: 9 }));
    await assertFails(updateDoc(doc(as('T'), at), { quizScore: 5, status: 'rejected' }));
    await assertSucceeds(updateDoc(doc(as('T'), at), { quizScore: 5 }));
    await assertSucceeds(submit('S1', 'Q1', quiz));
    await assertFails(updateDoc(doc(as('T'), 'attendance_records/Q1_S1'), { quizScore: 4 }));
  });
});

describe('reading records', () => {
  test('student reads own record; other students cannot', async () => {
    await assertSucceeds(getDoc(doc(as('S1'), 'attendance_records/OLD_S1')));
    await assertFails(getDoc(doc(as('S3'), 'attendance_records/OLD_S1')));
  });

  test('a student can check that they have no record yet, not that others do not', async () => {
    await assertSucceeds(getDoc(doc(as('S1'), 'attendance_records/X1_S1')));
    await assertFails(getDoc(doc(as('S1'), 'attendance_records/X1_S3')));
  });

  test('teacher dashboard query (sessionID + teacherID) is allowed', async () => {
    await assertSucceeds(getDocs(query(
      collection(as('T'), 'attendance_records'),
      where('sessionID', '==', 'OLD'),
      where('teacherID', '==', 'T'),
    )));
  });

  test('student history query (studentID == me) is allowed', async () => {
    await assertSucceeds(getDocs(query(collection(as('S1'), 'attendance_records'), where('studentID', '==', 'S1'))));
  });

  test('query without a teacherID/studentID filter is denied', async () => {
    await assertFails(getDocs(query(collection(as('S2'), 'attendance_records'), where('sessionID', '==', 'OLD'))));
  });
});

describe('attendance_sessions', () => {
  const session = (over = {}) => ({
    classID: 'C1', teacherID: 'T', mode: 'punch_in', ...ROOM, radius: 50,
    startTime: serverTimestamp(), status: 'active', ...over,
  });
  const start = (uid, id, over = {}, questions = 0, correct = KEY) => {
    const db = as(uid);
    const b = writeBatch(db);
    b.set(doc(db, `attendance_sessions/${id}`), session(over));
    for (let i = 0; i < questions; i++) {
      b.set(doc(db, `attendance_sessions/${id}/questions/${i}`), { order: i, text: `Q${i}`, options: ['a', 'b', 'c', 'd'] });
    }
    if (questions) b.set(doc(db, `attendance_sessions/${id}/private/answers`), { correct });
    return b.commit();
  };

  test('every signed-in student can see the session (assignment section 4)', async () => {
    await assertSucceeds(getDoc(doc(as('S2'), 'attendance_sessions/X1')));
  });

  test('only the class teacher starts a session, with the server time', async () => {
    await assertSucceeds(start('T', 'N1'));
    await assertFails(start('S1', 'N2', { teacherID: 'S1' }));
    await assertFails(start('T2', 'N3', { teacherID: 'T2' }));
    await assertFails(start('T', 'N4', { startTime: Timestamp.fromMillis(Date.now() + 600000) }));
    await assertFails(start('T', 'N5', { radius: 5000 }));
    await assertFails(start('T', 'N6', { latitude: 'x' }));
  });

  test('expiryTime can only be startTime + 2 minutes, once', async () => {
    const ref = doc(as('T'), 'attendance_sessions/N1');
    await assertSucceeds(start('T', 'N1'));
    const { seconds, nanoseconds } = (await getDoc(ref)).data().startTime;
    await assertFails(updateDoc(ref, { expiryTime: new Timestamp(seconds + 600, nanoseconds) }));
    await assertSucceeds(updateDoc(ref, { expiryTime: new Timestamp(seconds + 120, nanoseconds) }));
    await assertFails(updateDoc(ref, { expiryTime: new Timestamp(seconds + 121, nanoseconds) }));
  });

  test('a quiz needs its 5 questions and answers in the same write, then they are locked', async () => {
    await assertFails(start('T', 'N1', { mode: 'quiz' }));
    await assertFails(start('T', 'N2', { mode: 'quiz' }, 4));
    await assertFails(start('T', 'N3', { mode: 'quiz' }, 5, [0, 1]));
    await assertSucceeds(start('T', 'N4', { mode: 'quiz' }, 5));
    await assertFails(updateDoc(doc(as('T'), 'attendance_sessions/N4/private/answers'), { correct: [1, 1, 1, 1, 1] }));
    await assertFails(setDoc(doc(as('T'), 'attendance_sessions/X1/private/answers'), { correct: KEY }));
  });

  test('teacher can only close their own session, and not reopen it', async () => {
    const at = 'attendance_sessions/X1';
    await assertFails(updateDoc(doc(as('S1'), at), { status: 'closed' }));
    await assertFails(updateDoc(doc(as('T'), at), { radius: 9999 }));
    await assertFails(updateDoc(doc(as('T'), at), { startTime: serverTimestamp() }));
    await assertSucceeds(updateDoc(doc(as('T'), at), { status: 'closed' }));
    await assertFails(updateDoc(doc(as('T'), at), { status: 'active' }));
  });

  test('questions are for the class only', async () => {
    const read = (u) => getDocs(collection(as(u), 'attendance_sessions/Q1/questions'));
    await assertSucceeds(read('S1'));
    await assertSucceeds(read('T'));
    await assertFails(read('S2'));
  });

  test('students can read the answer key only after the session is over', async () => {
    await assertFails(getDoc(doc(as('S1'), 'attendance_sessions/Q1/private/answers')));
    await assertSucceeds(submit('S1', 'Q1', quiz));
    await assertFails(getDoc(doc(as('S1'), 'attendance_sessions/Q1/private/answers')));
    await assertSucceeds(getDoc(doc(as('T'), 'attendance_sessions/Q1/private/answers')));
    await assertSucceeds(getDoc(doc(as('S1'), 'attendance_sessions/OLD/private/answers')));
    await assertFails(getDoc(doc(as('S2'), 'attendance_sessions/OLD/private/answers')));
  });
});

describe('lecture materials', () => {
  const path = 'classes/C1/materials/M1';
  const link = (over = {}) => ({ title: 'Lecture 1', url: 'https://drive.google.com/x', createdAt: serverTimestamp(), ...over });
  const file = (over = {}) => ({ title: 'L1', fileName: 'l1.pdf', size: 5, chunks: 1, createdAt: serverTimestamp(), ...over });
  const part = (n) => ({ data: Bytes.fromUint8Array(new Uint8Array(n)) });

  test('only the owning teacher adds and deletes; enrolled students read', async () => {
    await assertFails(setDoc(doc(as('S1'), path), link()));
    await assertFails(setDoc(doc(as('T2'), path), link()));
    await assertFails(setDoc(doc(as('T2'), `${path}/chunks/0`), part(5)));
    await assertSucceeds(setDoc(doc(as('T'), `${path}/chunks/0`), part(5)));
    await assertSucceeds(setDoc(doc(as('T'), path), file()));
    await assertSucceeds(getDocs(query(collection(as('S1'), 'classes/C1/materials'), orderBy('createdAt', 'desc'))));
    await assertSucceeds(getDocs(collection(as('T'), 'classes/C1/materials')));
    await assertSucceeds(getDoc(doc(as('S1'), `${path}/chunks/0`)));
    await assertFails(getDocs(collection(as('S2'), 'classes/C1/materials')));
    await assertFails(getDoc(doc(as('S2'), `${path}/chunks/0`)));
    await assertFails(deleteDoc(doc(as('S1'), path)));
    await assertFails(updateDoc(doc(as('T'), path), { title: 'x' }));
    await assertSucceeds(deleteDoc(doc(as('T'), `${path}/chunks/0`)));
    await assertSucceeds(deleteDoc(doc(as('T'), path)));
  });

  test('size limits and safe links', async () => {
    await assertFails(setDoc(doc(as('T'), path), link({ url: 'javascript:alert(1)' })));
    await assertFails(setDoc(doc(as('T'), path), file({ size: 10485761 })));
    await assertFails(setDoc(doc(as('T'), path), file({ chunks: 13 })));
    await assertFails(setDoc(doc(as('T'), path), { ...file(), url: 'https://x.com' }));
    await assertFails(setDoc(doc(as('T'), `${path}/chunks/12`), part(5)));
    await assertFails(setDoc(doc(as('T'), `${path}/chunks/0`), part(900001)));
    await assertSucceeds(setDoc(doc(as('T'), `${path}/chunks/11`), part(900000)));
    await assertSucceeds(setDoc(doc(as('T'), path), link()));
  });
});

describe('reading a whole class', () => {
  test('the teacher reads all records of the class; nobody else', async () => {
    const all = (uid, t = uid) => getDocs(query(collection(as(uid), 'attendance_records'),
      where('classID', '==', 'C1'), where('teacherID', '==', t)));
    await assertSucceeds(all('T'));
    await assertFails(all('S1', 'T'));
  });
});

describe('users', () => {
  test('role cannot change after registration', async () => {
    await assertFails(updateDoc(doc(as('S1'), 'users/S1'), { role: 'teacher' }));
    await assertSucceeds(updateDoc(doc(as('S1'), 'users/S1'), { name: 'Ahmed Ali' }));
  });
});
