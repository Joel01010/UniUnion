// Storage rules: lost & found photos at lost_found/{uid}/{postId}/{file}.
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';

const env = await initializeTestEnvironment({ projectId: 'demo-uniunion',
  storage: { rules: readFileSync(new URL('../storage.rules', import.meta.url), 'utf8') } });
await env.clearStorage();

const ctx = (uid, token) => env.authenticatedContext(uid, token).storage();
const alice = ctx('alice', { email: 'alice@vitstudent.ac.in', email_verified: true });
const una = ctx('una', { email: 'una@vitstudent.ac.in', email_verified: false });
const ulf = ctx('ulf', { email: 'ulf@vitstudent.ac.in' });
const rev = ctx('rev', { email: 'play-reviewer@uniunion.app' });
const evil = ctx('evil', { email: 'evil@gmail.com', email_verified: true });

let fails = 0;
async function t(name, p, ok) { try { await (ok ? assertSucceeds(p) : assertFails(p)); console.log('ok  ', name); } catch (e) { fails++; console.log('FAIL', name, e.message); } }

const jpg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]);
const image = { contentType: 'image/jpeg' };
// UploadTask is a thenable; wrap it in a real Promise.
const put = (s, path, data = jpg, meta = image) => Promise.resolve(s.ref(path).put(data, meta));

await t('verified student uploads own photo', put(alice, 'lost_found/alice/P1/a.jpg'), true);
await t('verified student uploads to another uid DENIED', put(alice, 'lost_found/bob/P1/a.jpg'), false);
await t('non-image upload DENIED', put(alice, 'lost_found/alice/P1/a.txt', jpg, { contentType: 'text/plain' }), false);
await t('upload over 5 MB DENIED', put(alice, 'lost_found/alice/P1/big.jpg', new Uint8Array(5 * 1024 * 1024 + 1)), false);
await t('upload outside lost_found DENIED', put(alice, 'other/alice/a.jpg'), false);
await t('unverified student upload DENIED', put(una, 'lost_found/una/P1/a.jpg'), false);
await t('unverified student (no claim) upload DENIED', put(ulf, 'lost_found/ulf/P1/a.jpg'), false);
await t('reviewer (unverified) uploads', put(rev, 'lost_found/rev/P1/a.jpg'), true);
await t('gmail user upload DENIED', put(evil, 'lost_found/evil/P1/a.jpg'), false);

await t('unverified student views photo', alice.ref('lost_found/alice/P1/a.jpg').getMetadata().then(() =>
  una.ref('lost_found/alice/P1/a.jpg').getMetadata()), true);
await t('gmail user views photo DENIED', evil.ref('lost_found/alice/P1/a.jpg').getMetadata(), false);
await t('unauthenticated view DENIED', env.unauthenticatedContext().storage().ref('lost_found/alice/P1/a.jpg').getMetadata(), false);

// Photos uploaded before verification was required can still be deleted.
await env.withSecurityRulesDisabled(async (c) => {
  await c.storage().ref('lost_found/una/OLD/a.jpg').put(jpg, image);
});
await t('unverified student deletes own old photo', una.ref('lost_found/una/OLD/a.jpg').delete(), true);
await t("delete someone else's photo DENIED", una.ref('lost_found/alice/P1/a.jpg').delete(), false);
await t('verified student deletes own photo', alice.ref('lost_found/alice/P1/a.jpg').delete(), true);

await env.cleanup();
console.log(fails ? `${fails} FAILURES` : 'ALL PASSED');
process.exit(fails ? 1 : 0);
