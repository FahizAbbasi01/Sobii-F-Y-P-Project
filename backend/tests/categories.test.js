const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');
const h = require('./helpers');

const { api, auth } = h;

before(h.resetDb);
after(() => h.pool.end());

test('devices default to smartphone and listings can be filtered by category', async () => {
  const u = await h.registerUser('Cat');
  const phone = await h.registerDevice(u);
  assert.equal(phone.category, 'smartphone');
  const tab = await h.registerDevice(u, { category: 'tablet', brand: 'Apple', model: 'iPad Air' });
  assert.equal(tab.category, 'tablet');
  await h.createListing(u, phone);
  await h.createListing(u, tab, { title: 'iPad Air cellular' });

  const tablets = await api().get('/api/v1/listings?category=tablet');
  assert.equal(tablets.status, 200);
  assert.equal(tablets.body.total, 1);
  assert.equal(tablets.body.listings[0].device.category, 'tablet');

  const cats = await api().get('/api/v1/listings/categories');
  assert.equal(cats.status, 200);
  assert.deepEqual(cats.body.categories.map((c) => [c.category, c.count]), [['smartphone', 1], ['tablet', 1]]);

  const bad = await api().post('/api/v1/devices').set(auth(u)).send({ imei1: h.makeImei(), brand: 'X', model: 'Y', category: 'laptop' });
  assert.equal(bad.status, 400);
});
