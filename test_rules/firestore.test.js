// Security rules tests for firestore.rules, run against the local emulator:
//   npm test   (wraps `firebase emulators:exec`)
import { after, before, beforeEach, describe, test } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  addDoc,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  setDoc,
  updateDoc,
} from 'firebase/firestore';

let env;

const alice = () => env.authenticatedContext('alice').firestore();
const bob = () => env.authenticatedContext('bob').firestore();
const guest = () => env.unauthenticatedContext().firestore();

const product = { id: 'p1', title: 'Pixel 9', price: 79999, category: 'Smartphone' };

const quotation = (overrides = {}) => ({
  clientName: 'Acme Retail',
  createdAt: Timestamp.now(),
  lines: [{ productId: 'p1', title: 'Pixel 9', unitPrice: 75000, quantity: 1 }],
  rules: { markupPercent: 0, categoryMarkupPercent: {}, taxPercent: 18, rounding: 'none' },
  subtotal: 75000,
  taxPercent: 18,
  tax: 13500,
  total: 88500,
  itemCount: 1,
  ...overrides,
});

const pricingRules = (overrides = {}) => ({
  markupPercent: 15,
  categoryMarkupPercent: { Laptop: 5 },
  taxPercent: 18,
  rounding: 'endingIn9',
  ...overrides,
});

const userProduct = (overrides = {}) => ({
  id: 'mine1',
  title: 'Wireless headphones',
  price: 1499,
  rating: 0,
  thumbnail: 'https://firebasestorage.googleapis.com/v0/b/x/o/p.jpg',
  images: ['https://firebasestorage.googleapis.com/v0/b/x/o/p.jpg'],
  category: 'Audio',
  brand: 'Generic',
  description: 'Over-ear, 30h battery',
  isTrending: false,
  isNew: false,
  ui: { carousel: false },
  createdAt: Timestamp.now(),
  ...overrides,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-tagtweaker',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'products/p1'), product);
  });
});

after(async () => {
  await env?.cleanup();
});

describe('products', () => {
  test('signed-in users can read the catalog', async () => {
    await assertSucceeds(getDoc(doc(alice(), 'products/p1')));
    await assertSucceeds(getDocs(collection(alice(), 'products')));
  });

  test('unauthenticated users cannot read the catalog', async () => {
    await assertFails(getDoc(doc(guest(), 'products/p1')));
  });

  test('nobody can write the catalog from the client', async () => {
    await assertFails(setDoc(doc(alice(), 'products/p2'), product));
    await assertFails(updateDoc(doc(alice(), 'products/p1'), { price: 1 }));
    await assertFails(deleteDoc(doc(alice(), 'products/p1')));
  });
});

describe('user profiles', () => {
  test('owner can write allowed fields only', async () => {
    const ref = doc(alice(), 'users/alice');
    await assertSucceeds(setDoc(ref, { displayName: 'Alice' }));
    await assertFails(setDoc(ref, { displayName: 'Alice', role: 'admin' }));
    await assertFails(setDoc(ref, { displayName: 'x'.repeat(101) }));
  });

  test('other users cannot read or write a profile', async () => {
    await assertFails(getDoc(doc(bob(), 'users/alice')));
    await assertFails(setDoc(doc(bob(), 'users/alice'), { displayName: 'Mallory' }));
  });
});

describe('favourites', () => {
  test('owner can add a favourite whose id matches the doc id', async () => {
    await assertSucceeds(setDoc(doc(alice(), 'users/alice/favourites/p1'), product));
  });

  test('favourite id must match the document id', async () => {
    await assertFails(
      setDoc(doc(alice(), 'users/alice/favourites/p2'), product),
    );
  });

  test('oversized favourite documents are rejected', async () => {
    const big = { ...product };
    for (let i = 0; i < 25; i++) big[`f${i}`] = i;
    await assertFails(setDoc(doc(alice(), 'users/alice/favourites/p1'), big));
  });

  test("users cannot touch someone else's favourites", async () => {
    await assertFails(getDocs(collection(bob(), 'users/alice/favourites')));
    await assertFails(setDoc(doc(bob(), 'users/alice/favourites/p1'), product));
  });
});

describe('quotations', () => {
  const quotes = (db, uid = 'alice') => collection(db, `users/${uid}/quotations`);

  test('owner can create, read and delete a valid quotation', async () => {
    const ref = await assertSucceeds(addDoc(quotes(alice()), quotation()));
    await assertSucceeds(getDocs(quotes(alice())));
    await assertSucceeds(deleteDoc(doc(alice(), ref.path)));
  });

  test('quotations are immutable once saved', async () => {
    const ref = await addDoc(quotes(alice()), quotation());
    await assertFails(updateDoc(doc(alice(), ref.path), { total: 1 }));
  });

  test('other users cannot read or create quotations', async () => {
    await assertFails(getDocs(quotes(bob())));
    await assertFails(addDoc(quotes(bob()), quotation()));
  });

  test('rejects unknown or missing fields', async () => {
    await assertFails(addDoc(quotes(alice()), quotation({ approvedBy: 'me' })));
    const { total, ...withoutTotal } = quotation();
    await assertFails(addDoc(quotes(alice()), withoutTotal));
  });

  test('rejects invalid values', async () => {
    const invalid = [
      { clientName: 'x'.repeat(101) },
      { createdAt: 'yesterday' },
      { lines: [] },
      { lines: Array.from({ length: 201 }, () => ({})) },
      { total: -1 },
      { itemCount: 0 },
      { itemCount: 1.5 },
    ];
    for (const overrides of invalid) {
      await assertFails(addDoc(quotes(alice()), quotation(overrides)));
    }
  });
});

describe('pricing settings', () => {
  const rulesDoc = (db, uid = 'alice') => doc(db, `users/${uid}/settings/pricing`);

  test('owner can save and read pricing rules', async () => {
    await assertSucceeds(setDoc(rulesDoc(alice()), pricingRules()));
    await assertSucceeds(getDoc(rulesDoc(alice())));
  });

  test('only the pricing settings document is writable', async () => {
    await assertFails(
      setDoc(doc(alice(), 'users/alice/settings/other'), pricingRules()),
    );
  });

  test('rejects out-of-range or unknown rule values', async () => {
    const invalid = [
      { markupPercent: 501 },
      { markupPercent: -91 },
      { taxPercent: 101 },
      { rounding: 'bankers' },
      { extra: true },
    ];
    for (const overrides of invalid) {
      await assertFails(setDoc(rulesDoc(alice()), pricingRules(overrides)));
    }
  });

  test('owner can delete their pricing rules', async () => {
    await assertSucceeds(setDoc(rulesDoc(alice()), pricingRules()));
    await assertSucceeds(deleteDoc(rulesDoc(alice())));
  });

  test("users cannot read someone else's pricing rules", async () => {
    await assertFails(getDoc(rulesDoc(bob(), 'alice')));
  });
});

describe('own products', () => {
  const mine = (db, uid = 'alice', id = 'mine1') =>
    doc(db, `users/${uid}/products/${id}`);

  test('owner can create, read, edit and delete a valid product', async () => {
    await assertSucceeds(setDoc(mine(alice()), userProduct()));
    await assertSucceeds(getDoc(mine(alice())));
    await assertSucceeds(
      updateDoc(mine(alice()), { price: 1299, title: 'Headphones v2' }),
    );
    await assertSucceeds(deleteDoc(mine(alice())));
  });

  test('other users cannot read, write or delete them', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'users/alice/products/mine1'), userProduct());
    });
    await assertFails(getDoc(mine(bob(), 'alice')));
    await assertFails(setDoc(mine(bob(), 'alice'), userProduct()));
    await assertFails(deleteDoc(mine(bob(), 'alice')));
    await assertFails(getDocs(collection(bob(), 'users/alice/products')));
  });

  test('unauthenticated users have no access', async () => {
    await assertFails(getDoc(mine(guest(), 'alice')));
    await assertFails(setDoc(mine(guest(), 'alice'), userProduct()));
  });

  test('document id must match the id field', async () => {
    await assertFails(setDoc(mine(alice(), 'alice', 'other'), userProduct()));
  });

  test('rejects unknown or missing fields', async () => {
    await assertFails(setDoc(mine(alice()), userProduct({ isAdmin: true })));
    const { title, ...withoutTitle } = userProduct();
    await assertFails(setDoc(mine(alice()), withoutTitle));
    const { createdAt, ...withoutCreated } = userProduct();
    await assertFails(setDoc(mine(alice()), withoutCreated));
  });

  test('rejects invalid values', async () => {
    const invalid = [
      { title: '' },
      { title: 'x'.repeat(121) },
      { price: -1 },
      { price: 1000000001 },
      { price: '1499' },
      { category: 'x'.repeat(51) },
      { brand: 'x'.repeat(61) },
      { description: 'x'.repeat(2001) },
      { thumbnail: 'x'.repeat(2049) },
      { images: Array.from({ length: 11 }, () => 'u') },
      { createdAt: 'yesterday' },
    ];
    for (const overrides of invalid) {
      await assertFails(setDoc(mine(alice()), userProduct(overrides)));
    }
  });

  test('createdAt cannot be changed after creation', async () => {
    await assertSucceeds(setDoc(mine(alice()), userProduct()));
    await assertFails(
      updateDoc(mine(alice()), { createdAt: Timestamp.fromMillis(0) }),
    );
  });
});

describe('account deletion', () => {
  // The app deletes every user document client-side before deleting the
  // auth user, so every owner-delete below must be allowed.
  test('owner can delete all of their own data', async () => {
    await assertSucceeds(setDoc(doc(alice(), 'users/alice'), { displayName: 'A' }));
    await assertSucceeds(setDoc(doc(alice(), 'users/alice/favourites/p1'), product));
    await assertSucceeds(addDoc(collection(alice(), 'users/alice/quotations'), quotation()));
    await assertSucceeds(setDoc(doc(alice(), 'users/alice/settings/pricing'), pricingRules()));
    await assertSucceeds(setDoc(doc(alice(), 'users/alice/products/mine1'), userProduct()));

    await assertSucceeds(deleteDoc(doc(alice(), 'users/alice/favourites/p1')));
    const quotes = await getDocs(collection(alice(), 'users/alice/quotations'));
    for (const q of quotes.docs) await assertSucceeds(deleteDoc(q.ref));
    await assertSucceeds(deleteDoc(doc(alice(), 'users/alice/settings/pricing')));
    await assertSucceeds(deleteDoc(doc(alice(), 'users/alice/products/mine1')));
    await assertSucceeds(deleteDoc(doc(alice(), 'users/alice')));
  });

  test("a user cannot delete someone else's data", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'users/alice/settings/pricing'), pricingRules());
    });
    await assertFails(deleteDoc(doc(bob(), 'users/alice/settings/pricing')));
    await assertFails(deleteDoc(doc(bob(), 'users/alice')));
  });
});

describe('default deny', () => {
  test('unknown collections are closed', async () => {
    await assertFails(setDoc(doc(alice(), 'admin/config'), { open: true }));
    await assertFails(getDoc(doc(alice(), 'admin/config')));
  });
});
