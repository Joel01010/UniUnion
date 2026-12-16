import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';
import { setLogLevel, doc, setDoc, getDoc, updateDoc, deleteDoc, collection, serverTimestamp, Timestamp, writeBatch, query, where, orderBy, getDocs, runTransaction } from 'firebase/firestore';

const env = await initializeTestEnvironment({ projectId: 'demo-uniunion-chat',
  firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') } });
await env.clearFirestore();
// Students have verified their email; the reviewer account (created by hand
// in the console) has no email_verified claim; una signed up but has not
// clicked the verification link.
const ctx = (uid, email, verified = true) =>
  env.authenticatedContext(uid, { email, email_verified: verified }).firestore();
const mia = ctx('mia', 'mia@vitstudent.ac.in');
const olive = ctx('olive', 'olive@vitstudent.ac.in');
const tom = ctx('tom', 'tom@vitstudent.ac.in');
const rev = env.authenticatedContext('rev', { email: 'play-reviewer@uniunion.app' }).firestore();
const evil = ctx('evil', 'evil@gmail.com');
const una = ctx('una', 'una@vitstudent.ac.in', false);
setLogLevel('silent');
let fails = 0;
async function t(name, p, ok) { try { await (ok ? assertSucceeds(p) : assertFails(p)); console.log('ok  ', name); } catch (e) { fails++; console.log('FAIL', name, e.message); } }

const now = Timestamp.now();
await env.withSecurityRulesDisabled(async (c) => {
  const db = c.firestore();
  await setDoc(doc(db, 'listings/L1'), { ownerId: 'olive', type: 'item', title: 'Calc', status: 'active', createdAt: now });
  await setDoc(doc(db, 'listings/L2'), { ownerId: 'olive', type: 'item', title: 'Coat', status: 'active', createdAt: now });
  await setDoc(doc(db, 'listings/LR'), { ownerId: 'olive', type: 'item', title: 'Rev', status: 'active', createdAt: now });
  await setDoc(doc(db, 'lost_found_posts/P1'), { authorId: 'olive', type: 'found', title: 'ID card', status: 'open', createdAt: now });
});

// Same shape as ChatRepository.getOrCreateRoom.
const roomData = (me, other, type, ctxId, names) => ({
  participants: [me, other].sort(),
  participantNames: names ?? { [me]: 'Me', [other]: '' },
  contextType: type,
  contextId: ctxId,
  listingTitle: 'Calc',
  lastMessage: '',
  createdBy: me,
  createdAt: serverTimestamp(),
  updatedAt: serverTimestamp(),
});
const idFor = (type, ctxId, a, b) => `${type}_${ctxId}_${[a, b].sort().join('_')}`;
const getOrCreate = (db, me, other, type, ctxId) => runTransaction(db, async (tx) => {
  const ref = doc(db, 'chats', idFor(type, ctxId, me, other));
  const snap = await tx.get(ref);
  if (!snap.exists()) tx.set(ref, roomData(me, other, type, ctxId));
});

const R = idFor('listing', 'L1', 'mia', 'olive'); // listing_L1_mia_olive

// Lookup before create
await t('get missing room (own uid in id)', getDoc(doc(mia, 'chats', R)), true);
await t('get missing room (uid not in id) DENIED', getDoc(doc(tom, 'chats', R)), false);

// Create
await t('create room for two other users DENIED', setDoc(doc(tom, 'chats', R), roomData('mia', 'olive', 'listing', 'L1')), false);
await t('create room with random id DENIED', setDoc(doc(mia, 'chats', 'random123'), roomData('mia', 'olive', 'listing', 'L1')), false);
await t('create room with unsorted participants DENIED', setDoc(doc(mia, 'chats', R), { ...roomData('mia', 'olive', 'listing', 'L1'), participants: ['olive', 'mia'] }), false);
await t('create room with extra key DENIED', setDoc(doc(mia, 'chats', R), { ...roomData('mia', 'olive', 'listing', 'L1'), unreadCount: 0 }), false);
await t('create room with client timestamp DENIED', setDoc(doc(mia, 'chats', R), { ...roomData('mia', 'olive', 'listing', 'L1'), createdAt: now }), false);
await t('create room with lastMessage DENIED', setDoc(doc(mia, 'chats', R), { ...roomData('mia', 'olive', 'listing', 'L1'), lastMessage: 'hi' }), false);
await t('create room with foreign name key DENIED', setDoc(doc(mia, 'chats', R), roomData('mia', 'olive', 'listing', 'L1', { mia: 'M', tom: 'T' })), false);
await t('create room with user who is not the post owner DENIED', setDoc(doc(mia, 'chats', idFor('listing', 'L1', 'mia', 'tom')), roomData('mia', 'tom', 'listing', 'L1')), false);
await t('owner creates room about own listing DENIED', setDoc(doc(olive, 'chats', idFor('listing', 'L1', 'olive', 'tom')), roomData('olive', 'tom', 'listing', 'L1')), false);
await t('create room about missing listing DENIED', setDoc(doc(mia, 'chats', idFor('listing', 'NOPE', 'mia', 'olive')), roomData('mia', 'olive', 'listing', 'NOPE')), false);
await t('create room with bad contextType DENIED', setDoc(doc(mia, 'chats', idFor('user', 'L1', 'mia', 'olive')), roomData('mia', 'olive', 'user', 'L1')), false);
await t('gmail user creates room DENIED', setDoc(doc(evil, 'chats', idFor('listing', 'L1', 'evil', 'olive')), roomData('evil', 'olive', 'listing', 'L1')), false);
await t('create room as participant (transaction, like the app)', getOrCreate(mia, 'mia', 'olive', 'listing', 'L1'), true);
await t('getOrCreate again returns existing room', getOrCreate(mia, 'mia', 'olive', 'listing', 'L1'), true);
await t('owner getOrCreate of same room (exists) OK', getOrCreate(olive, 'olive', 'mia', 'listing', 'L1'), true);
await t('reviewer creates room', getOrCreate(rev, 'rev', 'olive', 'listing', 'LR'), true);
await t('create lost-and-found room', getOrCreate(mia, 'mia', 'olive', 'lost_found_post', 'P1'), true);
await t('overwrite existing room DENIED', setDoc(doc(mia, 'chats', R), roomData('mia', 'olive', 'listing', 'L1')), false);

// Read
await t('get room as participant', getDoc(doc(olive, 'chats', R)), true);
await t("get someone else's room DENIED", getDoc(doc(tom, 'chats', R)), false);
await t('chat list query', getDocs(query(collection(olive, 'chats'), where('participants', 'array-contains', 'olive'), orderBy('updatedAt', 'desc'))), true);
await t('chat list query for other user DENIED', getDocs(query(collection(tom, 'chats'), where('participants', 'array-contains', 'olive'))), false);

// Messages (same shape as ChatRepository.sendMessage)
const send = (db, uid, text, extra = {}) => {
  const b = writeBatch(db);
  b.set(doc(collection(db, `chats/${R}/messages`)), { senderId: uid, text, createdAt: serverTimestamp(), ...extra });
  b.update(doc(db, 'chats', R), { lastMessage: text, updatedAt: serverTimestamp() });
  return b.commit();
};
await t('send message (batch)', send(mia, 'mia', 'Is it available?'), true);
await t('owner replies', send(olive, 'olive', 'Yes'), true);
await t('message of exactly 1000 chars', send(mia, 'mia', 'a'.repeat(1000)), true);
await t('message > 1000 chars DENIED', send(mia, 'mia', 'a'.repeat(1001)), false);
await t('empty message DENIED', send(mia, 'mia', ''), false);
await t('message from non-participant DENIED', setDoc(doc(tom, `chats/${R}/messages/x1`), { senderId: 'tom', text: 'hi', createdAt: serverTimestamp() }), false);
await t('message spoofing sender DENIED', setDoc(doc(mia, `chats/${R}/messages/x2`), { senderId: 'olive', text: 'hi', createdAt: serverTimestamp() }), false);
await t('message with extra key DENIED', setDoc(doc(mia, `chats/${R}/messages/x3`), { senderId: 'mia', text: 'hi', createdAt: serverTimestamp(), imageUrl: 'x' }), false);
await t('message with client timestamp DENIED', setDoc(doc(mia, `chats/${R}/messages/x4`), { senderId: 'mia', text: 'hi', createdAt: now }), false);
await t('read messages as participant', getDocs(query(collection(olive, `chats/${R}/messages`), orderBy('createdAt', 'desc'))), true);
await t('read messages as non-participant DENIED', getDocs(collection(tom, `chats/${R}/messages`)), false);
let anyMsg;
await env.withSecurityRulesDisabled(async (c) => { anyMsg = (await getDocs(collection(c.firestore(), `chats/${R}/messages`))).docs[0].id; });
await t('edit message DENIED', updateDoc(doc(mia, `chats/${R}/messages/${anyMsg}`), { text: 'x' }), false);
await t('delete message DENIED', deleteDoc(doc(mia, `chats/${R}/messages/${anyMsg}`)), false);

// Room updates
await t('changing participants DENIED', updateDoc(doc(mia, 'chats', R), { participants: ['mia', 'tom'] }), false);
await t('changing context DENIED', updateDoc(doc(mia, 'chats', R), { contextId: 'L2' }), false);
await t('lastMessage > 1000 DENIED', updateDoc(doc(mia, 'chats', R), { lastMessage: 'a'.repeat(1001) }), false);
await t('set own name', updateDoc(doc(olive, 'chats', R), { 'participantNames.olive': 'Olive' }), true);
await t("set other's name DENIED", updateDoc(doc(olive, 'chats', R), { 'participantNames.mia': 'X' }), false);
await t('add third name DENIED', updateDoc(doc(mia, 'chats', R), { 'participantNames.tom': 'T' }), false);
await t('non-participant update DENIED', updateDoc(doc(tom, 'chats', R), { lastMessage: 'x' }), false);
await t('delete room DENIED', deleteDoc(doc(mia, 'chats', R)), false);

// Email verification: an unverified student can read their rooms but not
// start a chat or send messages.
const U = idFor('listing', 'L1', 'olive', 'una');
await env.withSecurityRulesDisabled(async (c) => {
  // A room from before verification was required.
  await setDoc(doc(c.firestore(), 'chats', U), { ...roomData('olive', 'una', 'listing', 'L1'), createdAt: now, updatedAt: now });
});
await t('unverified: start chat DENIED', getOrCreate(una, 'una', 'olive', 'listing', 'L2'), false);
await t('unverified: start lost-and-found chat DENIED', getOrCreate(una, 'una', 'olive', 'lost_found_post', 'P1'), false);
await t('unverified: get own room', getDoc(doc(una, 'chats', U)), true);
await t('unverified: chat list query', getDocs(query(collection(una, 'chats'), where('participants', 'array-contains', 'una'))), true);
await t('unverified: read messages', getDocs(collection(una, `chats/${U}/messages`)), true);
await t('unverified: send message DENIED', setDoc(doc(una, `chats/${U}/messages/u1`), { senderId: 'una', text: 'hi', createdAt: serverTimestamp() }), false);
await t('unverified: update room DENIED', updateDoc(doc(una, 'chats', U), { 'participantNames.una': 'Una' }), false);
await t('verified other side can still reply', setDoc(doc(olive, `chats/${U}/messages/o1`), { senderId: 'olive', text: 'hi', createdAt: serverTimestamp() }), true);
const revRoom = idFor('listing', 'LR', 'olive', 'rev');
await t('reviewer (unverified) sends message', setDoc(doc(rev, `chats/${revRoom}/messages/r1`), { senderId: 'rev', text: 'hi', createdAt: serverTimestamp() }), true);

// Blocking
await setDoc(doc(olive, 'users/olive/blocked/mia'), { blockedUid: 'mia', createdAt: serverTimestamp() });
await t('message to a user who blocked you DENIED', send(mia, 'mia', 'hello?'), false);
await t('message to a user you blocked DENIED', send(olive, 'olive', 'hi'), false);
await t('new room with a user who blocked you DENIED', getOrCreate(mia, 'mia', 'olive', 'listing', 'L2'), false);
await deleteDoc(doc(olive, 'users/olive/blocked/mia'));
await t('message after unblock', send(mia, 'mia', 'hello again'), true);
await t('new room after unblock', getOrCreate(mia, 'mia', 'olive', 'listing', 'L2'), true);

await env.cleanup();
console.log(fails ? `${fails} FAILURES` : 'ALL PASSED');
process.exit(fails ? 1 : 0);
