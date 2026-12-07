import assert from 'node:assert/strict';
import test from 'node:test';

import { createToolRunner } from '../src/ai/tools.js';
import { createMemoryRepository } from '../src/data/memoryRepository.js';

// One plan the way the seed script writes it: a single title, and each step with
// one placeName, because Itinerary and ItineraryStep have no per-language fields.
const plan = {
  itineraryId: '0b0000000000000000000001',
  title: 'A day in Alexandria: citadel, library, beach',
  cityId: '030000000000000000000001',
  totalCost: 550,
  datePosted: '2026-10-30T19:20:00.000Z',
  steps: [
    { stepOrder: 1, placeName: 'Qaitbay Citadel', visitTime: '09:30', cost: 170, description: 'The fort and the sea wall' },
    { stepOrder: 2, placeName: 'مكتبة الإسكندرية', visitTime: '12:30', cost: 170, description: 'المكتبة والمتاحف اللي جواها' },
    { stepOrder: 3, placeName: 'Mamoura Beach', visitTime: '15:30', cost: 210, description: 'Beach chairs and a swim' },
  ],
};

const cities = new Map([['030000000000000000000001', { nameEn: 'Alexandria', nameAr: 'الإسكندرية' }]]);

function stubRepo(overrides = {}) {
  return {
    async searchItineraries() { return [plan]; },
    async searchOutings() { return []; },
    async getCoverPhotos() { return new Map(); },
    async cityNamesById() { return new Map(cities); },
    ...overrides,
  };
}

test('searchItineraries returns the plan with its stops in order', async () => {
  const runTool = createToolRunner({ repo: stubRepo(), maxResults: 10 });
  const result = await runTool('searchItineraries', { city: 'Alexandria' }, { found: [], language: 'en' });

  assert.equal(result.payload.count, 1);
  const [got] = result.payload.itineraries;
  assert.equal(got.title, 'A day in Alexandria: citadel, library, beach');
  assert.equal(got.city, 'Alexandria');
  assert.equal(got.totalCost, 550);
  assert.equal(got.stopCount, 3);
  assert.deepEqual(got.steps.map((step) => step.order), [1, 2, 3]);
  assert.equal(got.steps[0].place, 'Qaitbay Citadel');
  assert.equal(got.steps[0].time, '09:30');
  assert.equal(got.steps[0].cost, 170);
  // The step text comes back exactly as stored: no translation to the reply language.
  assert.equal(got.steps[1].place, 'مكتبة الإسكندرية');
});

test('an itinerary never puts a card on the screen', async () => {
  const runTool = createToolRunner({ repo: stubRepo(), maxResults: 10 });
  const result = await runTool('searchItineraries', { city: 'الإسكندرية' }, { found: [], language: 'ar' });
  assert.deepEqual(result.cards, []);
  assert.match(result.payload.next, /Do not call showOutingCards/);
});

test('the city name resolves from Arabic and an unknown one is named back', async () => {
  const seen = [];
  const repo = stubRepo({
    async searchItineraries(filters) { seen.push(filters.cityName); return []; },
  });
  const runTool = createToolRunner({ repo, maxResults: 10 });

  await runTool('searchItineraries', { city: 'الإسكندرية' }, { found: [], language: 'ar' });
  assert.deepEqual(seen, ['Alexandria']);

  const bad = await runTool('searchItineraries', { city: 'Luxor' }, { found: [], language: 'en' });
  assert.match(bad.payload.error, /Cairo, Giza, Alexandria and Beni Suef/);
});

test('the itinerary limit is clamped', async () => {
  const seen = [];
  const repo = stubRepo({
    async searchItineraries(filters) { seen.push(filters.limit); return []; },
  });
  const runTool = createToolRunner({ repo, maxResults: 4 });

  await runTool('searchItineraries', { limit: 50 }, { found: [], language: 'en' });
  await runTool('searchItineraries', { limit: 0 }, { found: [], language: 'en' });
  await runTool('searchItineraries', {}, { found: [], language: 'en' });
  assert.deepEqual(seen, [4, 1, 3]);
});

test('the bundled itineraries load, are ordered, and add up', async () => {
  const repo = await createMemoryRepository({ ai: { defaultDailyLimit: 30 } });
  const plans = await repo.searchItineraries({ cityName: 'Alexandria', limit: 5 });

  assert.ok(plans.length > 0, 'Alexandria should have bundled itineraries');
  for (const one of plans) {
    const orders = one.steps.map((step) => step.stepOrder);
    assert.deepEqual(orders, [...orders].sort((a, b) => a - b), 'steps come back in stepOrder');
    const sum = one.steps.reduce((total, step) => total + step.cost, 0);
    assert.equal(sum, one.totalCost, `steps of ${one.itineraryId} add up to totalCost`);
  }
});

test('a city with no bundled itinerary returns nothing, not an error', async () => {
  const repo = await createMemoryRepository({ ai: { defaultDailyLimit: 30 } });
  const plans = await repo.searchItineraries({ cityName: 'Cairo' });
  assert.deepEqual(plans, []);
});

test('a keyword finds a plan through one of its stops', async () => {
  const repo = await createMemoryRepository({ ai: { defaultDailyLimit: 30 } });
  const plans = await repo.searchItineraries({ keyword: 'citadel' });
  assert.ok(plans.length > 0);
  assert.ok(plans.every((one) => one.title.toLowerCase().includes('citadel')
    || one.steps.some((step) => String(step.placeName).toLowerCase().includes('citadel')
      || String(step.description).toLowerCase().includes('citadel'))));
});
