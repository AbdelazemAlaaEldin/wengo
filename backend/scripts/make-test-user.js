/**
 * Creates one User document, so the AI Assistant can be tested against Atlas.
 *
 *   node scripts/make-test-user.js
 *
 * Why it is needed: the chat endpoint trusts the `x-user-id` header, and with
 * DATA_SOURCE=mongo it answers 401 unknown_user until a User document with that
 * id exists. The seed script only writes City, OutingPost and AppSettings, so
 * this fills in the one missing document.
 *
 * Reads MONGODB_URI and MONGODB_DB from .env, the same way the server does.
 * Uses only the packages already in package.json. Safe to run more than once:
 * it replaces the same _id instead of adding a second user.
 */

import 'dotenv/config';

import { MongoClient, ObjectId } from 'mongodb';

// The id used in the test command in the README, and one of the authors in the
// test data, so the cards and the daily counter line up with the seeded outings.
const USER_ID = process.env.TEST_USER_ID || '010000000000000000000001';
// Alexandria in the seeded City collection.
const CITY_ID = process.env.TEST_USER_CITY_ID || '030000000000000000000001';

const uri = process.env.MONGODB_URI;
const dbName = process.env.MONGODB_DB || 'Wengo';

if (!uri) {
  console.error('MONGODB_URI is empty. Put it in .env (copy .env.example to .env) or set it on the command line.');
  process.exit(1);
}

const client = new MongoClient(uri, { serverSelectionTimeoutMS: 10000 });

try {
  await client.connect();
  const db = client.db(dbName);

  const city = await db.collection('City').findOne({ _id: new ObjectId(CITY_ID) });
  if (!city) {
    console.warn(
      `Warning: no City document with _id ${CITY_ID}. Run "npm run seed:sample" first, or the assistant will not know the user's city.`,
    );
  }

  const user = {
    _id: new ObjectId(USER_ID),
    username: 'test_abdelazem',
    email: 'test@example.com',
    passwordHash: '',
    googleId: '',
    name: 'Abdelazem',
    language: 'AR',
    cityId: new ObjectId(CITY_ID),
    profilePhoto: '',
    emailVerified: true,
    createdAt: new Date(),
  };

  await db.collection('User').replaceOne({ _id: user._id }, user, { upsert: true });

  const saved = await db.collection('User').findOne({ _id: user._id });
  if (!saved) {
    console.error('The User document was not saved. Check the Atlas user\'s write permission on this database.');
    process.exitCode = 1;
  } else {
    console.log(
      `User ready: ${saved.name} <${saved.email}>, language ${saved.language}, city ${city ? city.name : CITY_ID}`,
    );
    console.log(`Send this header with every request:  x-user-id: ${USER_ID}`);
  }
} catch (error) {
  console.error(`Could not write the User document: ${error.message}`);
  console.error('Check MONGODB_URI in .env, and that this machine can reach Atlas (a legacy mongodb:// URI is fine).');
  process.exitCode = 1;
} finally {
  await client.close();
}
