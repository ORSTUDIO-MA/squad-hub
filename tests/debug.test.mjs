// تشخيص مؤقت
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, collection, setDoc, writeBatch, serverTimestamp, Timestamp, increment } from 'firebase/firestore';

const base = readFileSync('../firestore.rules', 'utf8');
const day = () => { const d = new Date(); return d.getUTCFullYear() * 10000 + (d.getUTCMonth() + 1) * 100 + d.getUTCDate(); };
const variants = {
  original: [],
  noCounted: [['&& counted(id);', ';']],
  noLimit: [['&& u.count <= dailyLimit()', '']],
  noAt: [['&& u.at == request.time', '']],
  noDay: [['&& u.day == today()', '']],
  noMsg: [['u.msg == id &&', '']],
  openUsage: [['match /usage/{id} {', 'match /usage/{id} { allow write: if true;']],
};

test('debug', async () => {
  for (const [name, edits] of Object.entries(variants)) {
    let rules = base;
    for (const [a, b] of edits) rules = rules.split(a).join(b);
    const env = await initializeTestEnvironment({ projectId: `demo-${name.toLowerCase()}`, firestore: { rules, host: '127.0.0.1', port: 8080 } });
    await env.withSecurityRulesDisabled(async (c) => {
      const f = c.firestore();
      await setDoc(doc(f, 'users/ali'), { name: 'ali' });
      await setDoc(doc(f, 'squads/s1'), { leaderId: 'ali', members: ['ali'] });
    });
    const db = env.authenticatedContext('ali').firestore();
    const out = [];
    for (const first of [true, false, false]) {
      const msg = doc(collection(db, 'squads/s1/messages'));
      const b = writeBatch(db);
      b.set(doc(db, 'usage/ali'), { day: day(), count: first ? 1 : increment(1), msg: msg.id, at: serverTimestamp() });
      b.set(msg, { uid: 'ali', name: 'ali', text: 'salam', at: Timestamp.now() });
      out.push(await b.commit().then(() => 'ok', (e) => 'DENIED ' + e.message.replace(/\s+/g, ' ')));
    }
    console.log('RESULT', name, JSON.stringify(out));
    await env.cleanup();
  }
});
