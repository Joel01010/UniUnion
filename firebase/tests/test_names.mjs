import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';
import { setLogLevel, doc, setDoc, serverTimestamp, Timestamp, runTransaction, updateDoc } from 'firebase/firestore';

const env = await initializeTestEnvironment({ projectId: 'demo-uniunion-names',
  firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') } });
await env.clearFirestore();
const ctx = (uid, email) => env.authenticatedContext(uid, { email, email_verified: true }).firestore();
const mia = ctx('mia', 'mia@vitstudent.ac.in');
const olive = ctx('olive', 'olive@vitstudent.ac.in');
setLogLevel('silent');
let fails = 0;
async function t(name, p, ok) { try { await (ok ? assertSucceeds(p) : assertFails(p)); console.log('ok  ', name); } catch (e) { fails++; console.log('FAIL', name, e.message); } }
const now = Timestamp.now();

// Same shape as Listing.toMap / LostFoundPost.toMap / ClassPost.toMap.
await t('olive creates listing with ownerName', setDoc(doc(olive, 'listings/L1'), {
  id: 'L1', ownerId: 'olive', ownerName: 'Olive Owner', type: 'item', title: 'Calc', description: 'd',
  category: 'other', deposit: null, dueDate: null, locationArea: 'Library', imageUrls: [], status: 'active',
  createdAt: now, updatedAt: now }), true);
await t('olive creates lost_found post with authorName', setDoc(doc(olive, 'lost_found_posts/P1'), {
  id: 'P1', authorId: 'olive', authorName: 'Olive Owner', type: 'found', title: 'ID card', description: '',
  category: 'other', tags: [], locationText: 'Gate', geo: null, imageUrls: [], status: 'open',
  dateTime: now, createdAt: now }), true);
await t('olive creates empty_class post with authorName', setDoc(doc(olive, 'empty_class_posts/E1'), {
  id: 'E1', authorId: 'olive', authorName: 'Olive Owner', block: 'AB1', roomNumber: '304', spottedAt: now,
  freeUntil: null, notes: '', expiresAt: Timestamp.fromMillis(Date.now() + 3600e3), confirmationsCount: 0, reportsCount: 0 }), true);
await t('olive closes listing', updateDoc(doc(olive, 'listings/L1'), { status: 'closed', updatedAt: serverTimestamp() }), true);
await t('olive reopens listing', updateDoc(doc(olive, 'listings/L1'), { status: 'active', updatedAt: serverTimestamp() }), true);
await t('olive resolves lost_found post', updateDoc(doc(olive, 'lost_found_posts/P1'), { status: 'resolved' }), true);
await t('olive reopens lost_found post', updateDoc(doc(olive, 'lost_found_posts/P1'), { status: 'open' }), true);
await t('mia cannot resolve olive post', updateDoc(doc(mia, 'lost_found_posts/P1'), { status: 'resolved' }), false);

// Poster names are optional strings of at most 100 characters.
const base = {
  listing: { ownerId: 'olive', type: 'item', title: 'Calc', status: 'active', createdAt: now },
  lf: { authorId: 'olive', type: 'found', title: 'ID card', status: 'open', createdAt: now },
  cp: { authorId: 'olive', block: 'AB1', roomNumber: '1', confirmationsCount: 0, reportsCount: 0 },
};
await t('listing without ownerName', setDoc(doc(olive, 'listings/N1'), base.listing), true);
await t('listing ownerName of 100 chars', setDoc(doc(olive, 'listings/N2'), { ...base.listing, ownerName: 'x'.repeat(100) }), true);
await t('listing ownerName over 100 chars DENIED', setDoc(doc(olive, 'listings/N3'), { ...base.listing, ownerName: 'x'.repeat(101) }), false);
await t('listing ownerName not a string DENIED', setDoc(doc(olive, 'listings/N4'), { ...base.listing, ownerName: 42 }), false);
await t('lost_found without authorName', setDoc(doc(olive, 'lost_found_posts/N1'), base.lf), true);
await t('lost_found authorName over 100 chars DENIED', setDoc(doc(olive, 'lost_found_posts/N2'), { ...base.lf, authorName: 'x'.repeat(101) }), false);
await t('lost_found authorName null DENIED', setDoc(doc(olive, 'lost_found_posts/N3'), { ...base.lf, authorName: null }), false);
await t('empty_class without authorName', setDoc(doc(olive, 'empty_class_posts/N1'), base.cp), true);
await t('empty_class authorName over 100 chars DENIED', setDoc(doc(olive, 'empty_class_posts/N2'), { ...base.cp, authorName: 'x'.repeat(101) }), false);
await t('empty_class authorName not a string DENIED', setDoc(doc(olive, 'empty_class_posts/N3'), { ...base.cp, authorName: ['x'] }), false);

const roomData = (me, other, type, ctxId, names) => ({
  participants: [me, other].sort(), participantNames: names, contextType: type, contextId: ctxId,
  listingTitle: 'Calc', lastMessage: '', createdBy: me, createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
const idFor = (type, ctxId, a, b) => `${type}_${ctxId}_${[a, b].sort().join('_')}`;
const create = (db, me, other, type, ctxId, names) => runTransaction(db, async (tx) => {
  const ref = doc(db, 'chats', idFor(type, ctxId, me, other));
  const snap = await tx.get(ref);
  if (!snap.exists()) tx.set(ref, roomData(me, other, type, ctxId, names));
});
await t('mia starts listing chat with owner name', create(mia, 'mia', 'olive', 'listing', 'L1', { mia: 'Mia', olive: 'Olive Owner' }), true);
await t('mia starts lost_found chat with owner name', create(mia, 'mia', 'olive', 'lost_found_post', 'P1', { mia: 'Mia', olive: 'Olive Owner' }), true);
await t('owner name over 100 chars DENIED', setDoc(doc(mia, 'chats', idFor('listing', 'L1', 'mia', 'olive') + 'x'), roomData('mia', 'olive', 'listing', 'L1', { mia: 'Mia', olive: 'x'.repeat(101) })), false);

await env.cleanup();
console.log(fails ? `${fails} FAILURES` : 'ALL PASSED');
process.exit(fails ? 1 : 0);
