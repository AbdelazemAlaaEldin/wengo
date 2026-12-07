/**
 * Loads the 40 sample outings and the 2 cities into MongoDB, with the same ids
 * as the test workbook, and creates the two indexes the AI Assistant needs.
 * Safe to run more than once: it replaces the same ids instead of adding more.
 *
 *   MONGODB_URI="mongodb+srv://..." npm run seed:sample
 */

import 'dotenv/config';
import fs from 'node:fs';

import { MongoClient, ObjectId } from 'mongodb';

const uri = process.env.MONGODB_URI;
const dbName = process.env.MONGODB_DB || 'Wengo';

if (!uri) {
  console.error('MONGODB_URI is empty. Set it in .env or on the command line.');
  process.exit(1);
}

const outings = JSON.parse(fs.readFileSync(new URL('../src/data/sample/outings.json', import.meta.url), 'utf8'));
const cities = JSON.parse(fs.readFileSync(new URL('../src/data/sample/cities.json', import.meta.url), 'utf8'));

const client = new MongoClient(uri, { serverSelectionTimeoutMS: 10000 });
await client.connect();
const db = client.db(dbName);

try {
  for (const city of cities) {
    await db.collection('City').replaceOne(
      { _id: new ObjectId(city.cityId) },
      { _id: new ObjectId(city.cityId), name: city.name, isActive: city.isActive },
      { upsert: true },
    );
  }

  for (const outing of outings) {
    const { postId, datePosted, ...rest } = outing;
    await db.collection('OutingPost').replaceOne(
      { _id: new ObjectId(postId) },
      { _id: new ObjectId(postId), ...rest, datePosted: new Date(datePosted) },
      { upsert: true },
    );
  }

  await db.collection('AppSettings').updateOne(
    {},
    { $set: { aiDailyMessageLimit: 30 } },
    { upsert: true },
  );

  // Data Plan section 5: AIUsage unique per user per day, AIChat deleted 15 days
  // after its last use.
  await db.collection('AIUsage').createIndex({ userId: 1, day: 1 }, { unique: true });
  await db.collection('AIChat').createIndex({ lastUsedAt: 1 }, { expireAfterSeconds: 15 * 24 * 60 * 60 });

  console.log(`Wengo (${dbName}): ${cities.length} cities, ${outings.length} outings, AppSettings and the two AI indexes ready.`);
} finally {
  await client.close();
}
