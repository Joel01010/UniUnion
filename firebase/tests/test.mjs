import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';
import { doc, setDoc, getDoc, updateDoc, deleteDoc, addDoc, collection, serverTimestamp, increment, Timestamp, writeBatch, query, where, getDocs } from 'firebase/firestore';

const env = await initializeTestEnvironment({ projectId: 'demo-uniunion',
  firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') } });
// Students have clicked the verification link (email_verified: true). The
// Play reviewer account is created by hand and never verified, so its token
// has no email_verified claim. "una" and "ulf" signed up but have not verified.
const alice = env.authenticatedContext('alice', { email: 'alice@vitstudent.ac.in', email_verified: true }).firestore();
const bob = env.authenticatedContext('bob', { email: 'Bob@VITSTUDENT.ac.in', email_verified: true }).firestore();
const rev = env.authenticatedContext('rev', { email: 'play-reviewer@uniunion.app' }).firestore();
const evil = env.authenticatedContext('evil', { email: 'evil@gmail.com', email_verified: true }).firestore();
const una = env.authenticatedContext('una', { email: 'una@vitstudent.ac.in', email_verified: false }).firestore();
const ulf = env.authenticatedContext('ulf', { email: 'ulf@vitstudent.ac.in' }).firestore();
const now = Timestamp.now();
let fails = 0;
async function t(name, p, ok) { try { await (ok ? assertSucceeds(p) : assertFails(p)); console.log('ok  ', name); } catch (e) { fails++; console.log('FAIL', name, e.message); } }

const profile = (uid, email) => ({ uid, email, displayName: 'A', photoUrl: null, createdAt: now, updatedAt: now, isVerified: false });
await t('user create', setDoc(doc(alice,'users/alice'), profile('alice','alice@vitstudent.ac.in')), true);
await t('reviewer user create', setDoc(doc(rev,'users/rev'), profile('rev','play-reviewer@uniunion.app')), true);
await t('gmail user create', setDoc(doc(evil,'users/evil'), profile('evil','evil@gmail.com')), false);
await t('user create verified', setDoc(doc(bob,'users/bob'), {...profile('bob','b'), isVerified: true}), false);
await t('user update updatedAt', updateDoc(doc(alice,'users/alice'), { updatedAt: serverTimestamp() }), true);
await t('user update name', updateDoc(doc(alice,'users/alice'), { displayName: 'New', updatedAt: serverTimestamp() }), true);
await t('user update isVerified', updateDoc(doc(alice,'users/alice'), { isVerified: true }), false);
await t('user read other', getDoc(doc(bob,'users/alice')), false);

await t('block', setDoc(doc(alice,'users/alice/blocked/bob'), { blockedUid: 'bob', createdAt: serverTimestamp() }), true);
await t('block again', setDoc(doc(alice,'users/alice/blocked/bob'), { blockedUid: 'bob', createdAt: serverTimestamp() }), true);
await t('block wrong id', setDoc(doc(alice,'users/alice/blocked/x'), { blockedUid: 'bob', createdAt: serverTimestamp() }), false);
await t('block self', setDoc(doc(alice,'users/alice/blocked/alice'), { blockedUid: 'alice' }), false);
await t('block extra key', setDoc(doc(alice,'users/alice/blocked/y'), { blockedUid: 'y', note: 1 }), false);
await t('block other user list', setDoc(doc(bob,'users/alice/blocked/z'), { blockedUid: 'z' }), false);
await t('read other block', getDocs(collection(bob,'users/alice/blocked')), false);

const rep = { reporterId: 'alice', targetType: 'listing', targetId: 'L1', targetOwnerId: '', reason: 'Spam', createdAt: serverTimestamp() };
await t('report', addDoc(collection(alice,'reports'), rep), true);
await t('report reviewer', addDoc(collection(rev,'reports'), {...rep, reporterId: 'rev'}), true);
await t('report as other', addDoc(collection(alice,'reports'), {...rep, reporterId: 'bob'}), false);
await t('report bad type', addDoc(collection(alice,'reports'), {...rep, targetType: 'x'}), false);
await t('report long reason', addDoc(collection(alice,'reports'), {...rep, reason: 'a'.repeat(501)}), false);
await t('report client time', addDoc(collection(alice,'reports'), {...rep, createdAt: now}), false);
await t('report read', getDocs(collection(alice,'reports')), false);

const listing = { id: 'L1', ownerId: 'alice', type: 'item', title: 'Calc', description: 'd', category: 'other', deposit: null, dueDate: null, locationArea: 'A', imageUrls: [], status: 'active', createdAt: now, updatedAt: now };
await t('listing create', setDoc(doc(alice,'listings/L1'), listing), true);
await t('listing reviewer create', setDoc(doc(rev,'listings/L2'), {...listing, ownerId: 'rev'}), true);
await t('listing money', setDoc(doc(alice,'listings/L3'), {...listing, type: 'money'}), false);
await t('listing amount', setDoc(doc(alice,'listings/L4'), {...listing, amount: 200}), false);
await t('listing empty title', setDoc(doc(alice,'listings/L5'), {...listing, title: ''}), false);
await t('listing other owner', setDoc(doc(alice,'listings/L6'), {...listing, ownerId: 'other_user'}), false);
await t('listing gmail read', getDocs(collection(evil,'listings')), false);
await t('my listings query', getDocs(query(collection(alice,'listings'), where('ownerId','==','alice'))), true);
await t('listing update status', updateDoc(doc(alice,'listings/L1'), { status: 'closed' }), true);
await t('listing delete by other', deleteDoc(doc(bob,'listings/L1')), false);

const lf = { id: 'P1', authorId: 'alice', type: 'lost', title: 'Bag', description: '', category: 'other', tags: [], locationText: '', geo: null, imageUrls: [], status: 'open', dateTime: now, createdAt: now };
await t('lf create', setDoc(doc(alice,'lost_found_posts/P1'), lf), true);
await t('lf bad type', setDoc(doc(alice,'lost_found_posts/P2'), {...lf, type: 'x'}), false);
await t('lf resolve', updateDoc(doc(alice,'lost_found_posts/P1'), { status: 'resolved' }), true);
await t('lf resolve by other', updateDoc(doc(bob,'lost_found_posts/P1'), { status: 'resolved' }), false);

const cp = { id: 'C1', authorId: 'alice', block: 'AB1', roomNumber: '1', spottedAt: now, freeUntil: null, notes: null, expiresAt: now, confirmationsCount: 0, reportsCount: 0 };
await t('class create', setDoc(doc(alice,'empty_class_posts/C1'), cp), true);
await t('class confirm', updateDoc(doc(bob,'empty_class_posts/C1'), { confirmationsCount: increment(1) }), true);
await t('class confirm +2', updateDoc(doc(bob,'empty_class_posts/C1'), { confirmationsCount: increment(2) }), false);
await t('class report+confirm', updateDoc(doc(bob,'empty_class_posts/C1'), { confirmationsCount: increment(1), reportsCount: increment(1) }), true);
await t('class reset count', updateDoc(doc(bob,'empty_class_posts/C1'), { reportsCount: 0 }), false);
await t('class other field', updateDoc(doc(bob,'empty_class_posts/C1'), { notes: 'x' }), false);
await t('class owner edit', updateDoc(doc(alice,'empty_class_posts/C1'), { notes: 'x' }), true);
await t('class owner transfer', updateDoc(doc(alice,'empty_class_posts/C1'), { authorId: 'bob' }), false);

// chats: see test_chat.mjs

// ---- Email verification ----
// Unverified students may set up their private profile and browse...
await t('unverified: user create (profile at sign-up)', setDoc(doc(una,'users/una'), profile('una','una@vitstudent.ac.in')), true);
await t('unverified: user update', updateDoc(doc(una,'users/una'), { displayName: 'Una', updatedAt: serverTimestamp() }), true);
await t('unverified: user update isVerified DENIED', updateDoc(doc(una,'users/una'), { isVerified: true }), false);
await t('unverified: read listings', getDocs(collection(una,'listings')), true);
await t('unverified: get listing', getDoc(doc(una,'listings/L1')), true);
await t('unverified: read lost & found', getDocs(collection(una,'lost_found_posts')), true);
await t('unverified: read empty classes', getDocs(collection(una,'empty_class_posts')), true);
await t('unverified (no claim): read listings', getDocs(collection(ulf,'listings')), true);
// ...but not write anything other users see.
await t('unverified: create listing DENIED', setDoc(doc(una,'listings/U1'), {...listing, id: 'U1', ownerId: 'una'}), false);
await t('unverified (no claim): create listing DENIED', setDoc(doc(ulf,'listings/U2'), {...listing, id: 'U2', ownerId: 'ulf'}), false);
await t('unverified: create lost & found DENIED', setDoc(doc(una,'lost_found_posts/U1'), {...lf, id: 'U1', authorId: 'una'}), false);
await t('unverified: create empty class DENIED', setDoc(doc(una,'empty_class_posts/U1'), {...cp, id: 'U1', authorId: 'una'}), false);
await t('unverified: confirm empty class DENIED', updateDoc(doc(una,'empty_class_posts/C1'), { confirmationsCount: increment(1) }), false);
await t('unverified: report DENIED', addDoc(collection(una,'reports'), {...rep, reporterId: 'una'}), false);
await t('unverified: block DENIED', setDoc(doc(una,'users/una/blocked/bob'), { blockedUid: 'bob', createdAt: serverTimestamp() }), false);
// Posts made before verification was required: can't be edited, can be deleted.
await env.withSecurityRulesDisabled(async (c) => {
  await setDoc(doc(c.firestore(), 'listings/OLD'), {...listing, id: 'OLD', ownerId: 'una'});
  await setDoc(doc(c.firestore(), 'users/una/blocked/x'), { blockedUid: 'x' });
});
await t('unverified: update own old listing DENIED', updateDoc(doc(una,'listings/OLD'), { status: 'closed' }), false);
await t('unverified: delete own old listing', deleteDoc(doc(una,'listings/OLD')), true);
await t('unverified: unblock', deleteDoc(doc(una,'users/una/blocked/x')), true);
await t('unverified: delete own user doc', deleteDoc(doc(una,'users/una')), true);
// Verified students (alice above) and the reviewer (no email_verified claim) can.
await t('reviewer (unverified) create lost & found', setDoc(doc(rev,'lost_found_posts/R1'), {...lf, id: 'R1', authorId: 'rev'}), true);
await t('reviewer (unverified) create empty class', setDoc(doc(rev,'empty_class_posts/R1'), {...cp, id: 'R1', authorId: 'rev'}), true);
await t('reviewer (unverified) confirm empty class', updateDoc(doc(rev,'empty_class_posts/C1'), { confirmationsCount: increment(1) }), true);
await t('reviewer (unverified) block', setDoc(doc(rev,'users/rev/blocked/alice'), { blockedUid: 'alice', createdAt: serverTimestamp() }), true);
await t('reviewer (unverified) update own listing', updateDoc(doc(rev,'listings/L2'), { status: 'closed' }), true);
const spoof = env.authenticatedContext('spoof', { email: 'Play-Reviewer@uniunion.app' }).firestore();
await t('reviewer address with other case, unverified, DENIED', setDoc(doc(spoof,'listings/S1'), {...listing, id: 'S1', ownerId: 'spoof'}), false);

// account deletion path
const bd = writeBatch(alice);
for (const d of (await getDocs(query(collection(alice,'listings'), where('ownerId','==','alice')))).docs) bd.delete(d.ref);
await t('delete my listings batch', bd.commit(), true);
await t('delete lf', deleteDoc(doc(alice,'lost_found_posts/P1')), true);
await t('delete class', deleteDoc(doc(alice,'empty_class_posts/C1')), true);
await t('unblock', deleteDoc(doc(alice,'users/alice/blocked/bob')), true);
await t('delete user doc', deleteDoc(doc(alice,'users/alice')), true);
await t('delete other user doc', deleteDoc(doc(bob,'users/rev')), false);

await env.cleanup();
console.log(fails ? `${fails} FAILURES` : 'ALL PASSED');
process.exit(fails ? 1 : 0);
