// كيجرب القواعد بنفس العمليات لي كيدير التطبيق
import { test, before, after } from 'node:test';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds as ok, assertFails as no }
  from '@firebase/rules-unit-testing';
import {
  doc, collection, getDoc, getDocs, setDoc, addDoc, updateDoc, deleteDoc, writeBatch,
  query, where, orderBy, limit, serverTimestamp, Timestamp, arrayUnion, arrayRemove,
  increment, deleteField,
} from 'firebase/firestore';

let env;
const ADMIN = 'admin@test.com';
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-squadhub',
    firestore: {
      rules: readFileSync('../firestore.rules', 'utf8').replace("'ADMIN_EMAIL'", `'${ADMIN}'`),
      host: '127.0.0.1', port: 8080,
    },
  });
});
after(() => env.cleanup());

const as = (uid) => env.authenticatedContext(uid, { email: `${uid}@test.com`, email_verified: true }).firestore();
const admin = () => env.authenticatedContext('boss', { email: ADMIN, email_verified: true }).firestore();
const fake = () => env.authenticatedContext('fake', { email: ADMIN, email_verified: false }).firestore();
const guest = () => env.unauthenticatedContext().firestore();
const day = () => { const d = new Date(); return d.getUTCFullYear() * 10000 + (d.getUTCMonth() + 1) * 100 + d.getUTCDate(); };

function send(db, uid, room, first) {
  const msg = doc(collection(db, `${room}/messages`));
  const b = writeBatch(db);
  b.set(doc(db, `usage/${uid}`), { day: day(), count: first ? 1 : increment(1), msg: msg.id, at: serverTimestamp() }, { merge: true });
  b.set(msg, { uid, name: uid, text: 'salam', at: Timestamp.now() });
  return b.commit();
}

test('البروفايل', async () => {
  for (const u of ['ali', 'sami', 'omar', 'zed']) {
    await ok(setDoc(doc(as(u), `users/${u}`), { name: u, gameId: '1', role: 'Rusher', level: 'متوسط' }));
  }
  await no(setDoc(doc(as('ali'), 'users/sami'), { name: 'x' }));
  await no(getDoc(doc(guest(), 'users/ali')));
  await ok(updateDoc(doc(as('ali'), 'users/ali'), { lastSeen: serverTimestamp(), bio: 'hi', friends: arrayUnion('sami') }));
  await ok(getDocs(query(collection(as('ali'), 'users'), limit(100))));
});

test('الإعلانات', async () => {
  const post = {
    type: 'player', squadId: null, name: 'ali', text: '', createdAt: serverTimestamp(),
    expiresAt: Timestamp.fromDate(new Date(Date.now() + 7 * 864e5)),
  };
  await ok(setDoc(doc(as('ali'), 'posts/ali'), post));
  await ok(updateDoc(doc(as('ali'), 'posts/ali'), { photo: 'abc', createdAt: serverTimestamp() }));
  await ok(getDocs(query(collection(guest(), 'posts'), orderBy('createdAt', 'desc'), limit(40))));
  await no(setDoc(doc(as('sami'), 'posts/ali'), post));
});

test('السكواد: فتح، طلب، قبول، دعوة، خروج', async () => {
  const leader = as('ali');
  await ok(setDoc(doc(leader, 'squads/s1'), {
    name: 'S', tag: 'T', leaderId: 'ali', members: ['ali'], memberNames: { ali: 'ali' },
    boardLocked: false, createdAt: serverTimestamp(),
  }));
  await ok(getDocs(query(collection(leader, 'squads'), where('members', 'array-contains', 'ali'), limit(1))));
  // طلب انضمام
  await ok(getDoc(doc(as('sami'), 'squads/s1/requests/sami')));
  await ok(setDoc(doc(as('sami'), 'squads/s1/requests/sami'), { name: 'sami', role: 'Rusher', at: serverTimestamp() }));
  await no(updateDoc(doc(as('sami'), 'squads/s1'), { members: arrayUnion('sami') }));
  await ok(getDocs(collection(leader, 'squads/s1/requests')));
  let b = writeBatch(leader);
  b.update(doc(leader, 'squads/s1'), { members: arrayUnion('sami'), 'memberNames.sami': 'sami' });
  b.delete(doc(leader, 'squads/s1/requests/sami'));
  b.set(doc(collection(leader, 'squads/s1/log')), { text: 'x', at: serverTimestamp() });
  await ok(b.commit());
  // دعوة
  await ok(getDocs(query(collection(leader, 'invites'), where('squadId', '==', 's1'), where('from', '==', 'ali'))));
  await ok(setDoc(doc(leader, 'invites/s1_omar'), { squadId: 's1', from: 'ali', to: 'omar', toName: 'omar', at: serverTimestamp() }));
  await ok(getDocs(query(collection(as('omar'), 'invites'), where('to', '==', 'omar'))));
  const omar = as('omar');
  b = writeBatch(omar);
  b.update(doc(omar, 'squads/s1'), { members: arrayUnion('omar'), 'memberNames.omar': 'omar' });
  b.delete(doc(omar, 'invites/s1_omar'));
  await ok(b.commit());
  await ok(addDoc(collection(omar, 'squads/s1/log'), { text: 'دخل', at: serverTimestamp() }));
  // خروج
  b = writeBatch(omar);
  b.set(doc(collection(omar, 'squads/s1/log')), { text: 'خرج', at: serverTimestamp() });
  b.update(doc(omar, 'squads/s1'), { members: arrayRemove('omar'), 'memberNames.omar': deleteField() });
  await ok(b.commit());
  // القائد
  await ok(updateDoc(doc(leader, 'squads/s1'), { bio: 'b', news: 'n', rules: 'r', closed: true, banner: 'brand', logo: 'x', goals: arrayUnion('رانكد') }));
  await no(updateDoc(doc(as('sami'), 'squads/s1'), { news: 'hack' }));
});

test('دردشة السكواد واللوحة والجدول', async () => {
  await ok(send(as('ali'), 'ali', 'squads/s1', true));
  await ok(send(as('ali'), 'ali', 'squads/s1', false));
  await ok(send(as('sami'), 'sami', 'squads/s1', true));
  await no(addDoc(collection(as('ali'), 'squads/s1/messages'), { uid: 'ali', name: 'ali', text: 'no counter', at: Timestamp.now() }));
  await ok(getDocs(query(collection(as('sami'), 'squads/s1/messages'), orderBy('at', 'desc'), limit(150))));
  await ok(setDoc(doc(as('sami'), 'squads/s1/presence/sami'), { name: 'sami', readAt: Timestamp.now() }, { merge: true }));
  await ok(getDocs(query(collection(as('sami'), 'squads/s1/messages'), where('pinned', '==', true), limit(1))));
  await ok(addDoc(collection(as('sami'), 'squads/s1/strokes'), { uid: 'sami', at: Timestamp.now() }));
  await ok(addDoc(collection(as('sami'), 'squads/s1/plans'), { title: 'p', strokes: [], at: serverTimestamp() }));
  await ok(addDoc(collection(as('ali'), 'squads/s1/events'), { title: 'e', at: Timestamp.now() }));
  await ok(getDocs(collection(as('sami'), 'squads/s1/events')));
  await no(getDocs(collection(as('zed'), 'squads/s1/messages')));
  // صور الخرائط
  await ok(setDoc(doc(as('ali'), 'squads/s1/maps/Bermuda'), { image: 'abc', at: serverTimestamp() }));
  await ok(getDoc(doc(as('sami'), 'squads/s1/maps/Bermuda')));
  await no(setDoc(doc(as('sami'), 'squads/s1/maps/Bermuda'), { image: 'x' }));
  await no(getDoc(doc(as('zed'), 'squads/s1/maps/Bermuda')));
});

test('الحد اليومي', async () => {
  await env.withSecurityRulesDisabled((c) =>
    setDoc(doc(c.firestore(), 'usage/sami'), { day: day(), count: 100, msg: 'x', at: Timestamp.now() }));
  await no(send(as('sami'), 'sami', 'squads/s1', false));
  await ok(setDoc(doc(admin(), 'plans/sami'), { plan: 'premium', until: null, at: serverTimestamp() }));
  await ok(send(as('sami'), 'sami', 'squads/s1', false));
  await no(setDoc(doc(as('sami'), 'plans/sami'), { plan: 'plus' }));
  await ok(getDocs(collection(guest(), 'plans')));
});

test('العداد: يوم جديد، وبلا merge مرفوض', async () => {
  await env.withSecurityRulesDisabled((c) =>
    setDoc(doc(c.firestore(), 'usage/ali'), { day: 20000101, count: 90, msg: 'x', at: Timestamp.now() }));
  await ok(send(as('ali'), 'ali', 'squads/s1', true));
  for (let i = 0; i < 3; i++) await ok(send(as('ali'), 'ali', 'squads/s1', false));
  // الغلط القديم: set بلا merge مع increment
  const db = as('ali');
  const msg = doc(collection(db, 'squads/s1/messages'));
  const b = writeBatch(db);
  b.set(doc(db, 'usage/ali'), { day: day(), count: increment(1), msg: msg.id, at: serverTimestamp() });
  b.set(msg, { uid: 'ali', name: 'ali', text: 'salam', at: Timestamp.now() });
  await no(b.commit());
});

test('الدردشة الخاصة', async () => {
  const a = as('ali');
  await ok(getDoc(doc(a, 'dms/ali_sami')));
  await ok(setDoc(doc(a, 'dms/ali_sami'), {
    members: ['ali', 'sami'], names: { ali: 'ali', sami: 'sami' }, lastText: '', lastBy: 'ali',
    lastAt: Timestamp.now(), seen: {},
  }));
  await ok(send(a, 'ali', 'dms/ali_sami', false));
  await ok(updateDoc(doc(a, 'dms/ali_sami'), { lastText: 't', lastBy: 'ali', lastAt: Timestamp.now() }));
  await ok(updateDoc(doc(as('sami'), 'dms/ali_sami'), { 'seen.sami': Timestamp.now() }));
  await ok(getDocs(query(collection(as('sami'), 'dms'), where('members', 'array-contains', 'sami'))));
  await ok(setDoc(doc(as('sami'), 'dms/ali_sami/presence/sami'), { name: 'sami' }, { merge: true }));
  await no(getDocs(collection(as('zed'), 'dms/ali_sami/messages')));
});

test('الدعم', async () => {
  const z = as('zed');
  await ok(getDoc(doc(z, 'tickets/zed')));
  await ok(setDoc(doc(z, 'tickets/zed'), { from: 'zed', name: 'zed', type: 't', status: 'closed', userUnread: false, lastText: '', lastAt: serverTimestamp() }));
  await ok(addDoc(collection(z, 'tickets/zed/messages'), { uid: 'zed', text: 'help', at: serverTimestamp() }));
  await ok(updateDoc(doc(z, 'tickets/zed'), { lastText: 'help', lastAt: serverTimestamp(), status: 'open', userUnread: false }));
  await ok(getDocs(query(collection(z, 'tickets'), where('from', '==', 'zed'))));
  await ok(getDocs(query(collection(admin(), 'tickets'), orderBy('lastAt', 'desc'), limit(100))));
  await ok(addDoc(collection(admin(), 'tickets/zed/messages'), { uid: 'boss', text: 'ok', at: serverTimestamp() }));
  await ok(updateDoc(doc(admin(), 'tickets/zed'), { status: 'answered', userUnread: true }));
  await ok(getDoc(doc(admin(), 'tickets/omar')));
  await no(getDoc(doc(as('ali'), 'tickets/zed')));
});

test('لوحة الأدمين والحماية', async () => {
  const boss = admin();
  await ok(getDoc(doc(boss, 'admin/access')));
  await no(getDoc(doc(fake(), 'admin/access')));
  await no(getDoc(doc(as('ali'), 'admin/access')));
  await ok(addDoc(collection(as('ali'), 'reports'), { from: 'ali', target: 'user/sami', reason: 'r', at: serverTimestamp() }));
  await ok(getDocs(query(collection(boss, 'reports'), orderBy('at', 'desc'), limit(100))));
  await no(getDocs(collection(as('ali'), 'reports')));
  for (const k of ['announcement', 'ad', 'links']) await ok(setDoc(doc(boss, `config/${k}`), { text: 'x' }));
  await ok(getDocs(collection(boss, 'banned')));
  await ok(updateDoc(doc(boss, 'users/sami'), { photo: deleteField() }));
  await no(updateDoc(doc(boss, 'users/sami'), { name: 'changed' }));
  await ok(setDoc(doc(boss, 'banned/zed'), { at: serverTimestamp() }));
  await ok(getDoc(doc(as('zed'), 'banned/zed')));
  await no(getDoc(doc(as('zed'), 'users/ali')));
  await ok(deleteDoc(doc(boss, 'posts/ali')));
  await ok(deleteDoc(doc(boss, 'banned/zed')));
});

test('البطولات', async () => {
  const boss = admin();
  await ok(setDoc(doc(boss, 'tournaments/t1'), { title: 't', status: 'open', winner: '', slots: 8, at: Timestamp.now() }));
  await ok(setDoc(doc(as('ali'), 'tournaments/t1/teams/s1'), { name: 'S', tag: 'T', leaderId: 'ali', at: serverTimestamp() }));
  await no(setDoc(doc(as('sami'), 'tournaments/t1/teams/s1'), { leaderId: 'sami' }));
  await ok(getDoc(doc(as('sami'), 'tournaments/t1/teams/s1/secret/room')));
  await ok(setDoc(doc(boss, 'tournaments/t1/teams/s1/secret/room'), { id: '1', code: '2', at: serverTimestamp() }));
  await ok(getDoc(doc(as('sami'), 'tournaments/t1/teams/s1/secret/room')));
  await no(getDoc(doc(as('omar'), 'tournaments/t1/teams/s1/secret/room')));
  await ok(updateDoc(doc(boss, 'tournaments/t1'), { winner: 'S', winnerId: 's1', status: 'done' }));
  await ok(getDocs(query(collection(as('omar'), 'tournaments'), where('winnerId', '==', 's1'))));
});

test('مسح السكواد', async () => {
  await ok(deleteDoc(doc(as('ali'), 'posts/ali')));
  await ok(deleteDoc(doc(as('ali'), 'squads/s1')));
});
