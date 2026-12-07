/**
 * Loads the full place set into MongoDB, in the same shape the app reads from
 * Firestore: City with nameEn/nameAr, OutingPost with the bilingual text fields,
 * plus its CostItem and Photo rows.
 *
 * Safe to run more than once: every document is keyed by its own id, so a second
 * run updates in place instead of adding duplicates. A row that replaces an
 * older test row keeps that row's postId, so it is updated, not duplicated, and
 * the cost items and photos that belonged to the old row are removed.
 *
 *   node scripts/seed-places.js                 // dry run, prints what would change
 *   node scripts/seed-places.js --commit        // writes
 *   node scripts/seed-places.js --file path.json --commit
 *
 * The file is the places.json the place loader ships: { cities, outingPosts,
 * costItems, photos }. Without --file it reads data/places.json next to the repo.
 */

import 'dotenv/config';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { MongoClient, ObjectId } from 'mongodb';

const ROOT = path.dirname(path.dirname(fileURLToPath(import.meta.url)));

function argValue(name) {
  const i = process.argv.indexOf(name);
  return i === -1 ? null : process.argv[i + 1] ?? null;
}

const commit = process.argv.includes('--commit');
const file = argValue('--file') || process.env.PLACES_FILE || path.join(ROOT, 'data', 'places.json');
const uri = process.env.MONGODB_URI;
const dbName = process.env.MONGODB_DB || 'Wengo';

if (!uri) {
  console.error('MONGODB_URI is empty. Set it in .env or on the command line.');
  process.exit(1);
}
if (!fs.existsSync(file)) {
  console.error(`Places file not found: ${file}`);
  console.error('Pass --file with the path to places.json.');
  process.exit(1);
}

const data = JSON.parse(fs.readFileSync(file, 'utf8'));
const cities = data.cities ?? [];
const posts = data.outingPosts ?? [];
const costItems = data.costItems ?? [];
const photos = data.photos ?? [];

// The itineraries live in their own file (20 plans and their 50 steps, from the
// Itinerary and ItineraryStep test workbooks). Pass --itineraries to point at
// another one; without the file the run only loads places.
const itinerariesFile = argValue('--itineraries')
  || process.env.ITINERARIES_FILE
  || path.join(ROOT, 'src', 'data', 'sample', 'itineraries.json');
const itineraryData = fs.existsSync(itinerariesFile)
  ? JSON.parse(fs.readFileSync(itinerariesFile, 'utf8'))
  : { itineraries: [], itinerarySteps: [] };
const plans = itineraryData.itineraries ?? [];
const planSteps = itineraryData.itinerarySteps ?? [];

/** Every id in this file is a 24-character hex string, which is what the app uses. */
function oid(value, what) {
  const text = String(value ?? '');
  if (!/^[0-9a-f]{24}$/i.test(text)) throw new Error(`${what} is not a 24-character hex id: ${text}`);
  return new ObjectId(text);
}

function chunks(list, size) {
  const out = [];
  for (let i = 0; i < list.length; i += size) out.push(list.slice(i, i + size));
  return out;
}

/** The OutingPost document, in the shape the backend reads. */
function postDoc(p) {
  return {
    postId: p.postId,
    authorId: p.authorId,
    cityId: p.cityId,
    city: p.city,
    nameEn: p.nameEn,
    nameAr: p.nameAr,
    areaEn: p.areaEn,
    areaAr: p.areaAr,
    addressEn: p.addressEn,
    addressAr: p.addressAr,
    titleEn: p.titleEn,
    titleAr: p.titleAr,
    descriptionEn: p.descriptionEn,
    descriptionAr: p.descriptionAr,
    reviewEn: p.reviewEn,
    reviewAr: p.reviewAr,
    numberOfPeople: p.numberOfPeople,
    totalCost: p.totalCost,
    costPerPerson: p.costPerPerson,
    isKidFriendly: p.isKidFriendly,
    authorRating: p.authorRating,
    visitorsAverageRating: p.visitorsAverageRating,
    ratingsCount: p.ratingsCount,
    vibes: p.vibes,
    datePosted: new Date(p.datePosted),
    // The old rows carry a single placeName; keep it filled so a reader that
    // still asks for it shows the place instead of a blank card.
    placeName: p.nameEn,
  };
}

/** Photo rows carry a position, so the backend can pick the cover (position 1). */
function photoDocsFor(rows) {
  const byPost = new Map();
  for (const ph of rows) {
    if (!byPost.has(ph.postId)) byPost.set(ph.postId, []);
    byPost.get(ph.postId).push(ph);
  }
  const out = [];
  for (const list of byPost.values()) {
    list.forEach((ph, index) => {
      out.push({
        photoId: ph.photoId,
        postId: ph.postId,
        url: ph.url ?? '',
        caption: ph.caption ?? '',
        position: index + 1,
      });
    });
  }
  return out;
}

const photoDocs = photoDocsFor(photos);

console.log(`\nWengo places -> MongoDB ${dbName}  ${commit ? '(COMMIT)' : '(DRY RUN, nothing is written)'}`);
console.log(`  file         : ${file}`);
console.log(`  cities       : ${cities.length}`);
console.log(`  outing posts : ${posts.length}`);
console.log(`  cost items   : ${costItems.length}`);
console.log(`  photos       : ${photoDocs.length}`);
console.log(`  itineraries  : ${plans.length} (${planSteps.length} steps)`);
console.log(`  itin. file   : ${itinerariesFile}`);
console.log('');

const client = new MongoClient(uri, { serverSelectionTimeoutMS: 10000 });
await client.connect();
const db = client.db(dbName);

try {
  const City = db.collection('City');
  const OutingPost = db.collection('OutingPost');
  const CostItem = db.collection('CostItem');
  const Photo = db.collection('Photo');
  const Itinerary = db.collection('Itinerary');
  const ItineraryStep = db.collection('ItineraryStep');

  // 1. cities ------------------------------------------------------------
  let cityCreated = 0;
  let cityUpdated = 0;
  for (const c of cities) {
    const _id = oid(c.cityId, 'City.cityId');
    const exists = await City.findOne({ _id }, { projection: { _id: 1 } });
    if (exists) cityUpdated += 1; else cityCreated += 1;
    console.log(`  City ${String(c.nameEn).padEnd(12)} ${exists ? 'update' : 'create'}`);
    if (commit) {
      await City.replaceOne(
        { _id },
        { _id, cityId: c.cityId, nameEn: c.nameEn, nameAr: c.nameAr, isActive: c.isActive !== false },
        { upsert: true },
      );
    }
  }

  // 2. outing posts ------------------------------------------------------
  const postIds = posts.map((p) => p.postId);
  const existingPosts = await OutingPost
    .find({ _id: { $in: postIds.map((id) => oid(id, 'OutingPost.postId')) } }, { projection: { _id: 1 } })
    .toArray();
  const existingSet = new Set(existingPosts.map((doc) => String(doc._id)));
  const created = postIds.filter((id) => !existingSet.has(id)).length;
  const updated = postIds.length - created;
  console.log(`\n  OutingPost: ${created} new, ${updated} updated`);

  if (commit) {
    for (const group of chunks(posts, 200)) {
      await OutingPost.bulkWrite(group.map((p) => {
        const doc = postDoc(p);
        const _id = oid(p.postId, 'OutingPost.postId');
        return { replaceOne: { filter: { _id }, replacement: { _id, ...doc }, upsert: true } };
      }));
    }
  }

  // 3. cost items: keep only the rows shipped for these posts ------------
  const wantedItems = new Map();
  for (const item of costItems) {
    if (!wantedItems.has(item.postId)) wantedItems.set(item.postId, new Set());
    wantedItems.get(item.postId).add(item.costItemId);
  }
  const staleItemIds = [];
  for (const group of chunks([...wantedItems.keys()], 200)) {
    const docs = await CostItem
      .find({ postId: { $in: group.map((id) => oid(id, 'CostItem.postId')) } }, { projection: { _id: 1, costItemId: 1, postId: 1 } })
      .toArray();
    for (const doc of docs) {
      if (!wantedItems.get(String(doc.postId))?.has(String(doc.costItemId ?? doc._id))) staleItemIds.push(doc._id);
    }
  }
  console.log(`  CostItem: ${costItems.length} to write, ${staleItemIds.length} old rows to remove`);

  if (commit) {
    if (staleItemIds.length) await CostItem.deleteMany({ _id: { $in: staleItemIds } });
    for (const group of chunks(costItems, 500)) {
      await CostItem.bulkWrite(group.map((item) => {
        const _id = oid(item.costItemId, 'CostItem.costItemId');
        return {
          replaceOne: {
            filter: { _id },
            replacement: {
              _id,
              costItemId: item.costItemId,
              postId: oid(item.postId, 'CostItem.postId'),
              category: item.category,
              amount: item.amount,
            },
            upsert: true,
          },
        };
      }));
    }
  }

  // 4. photos: same rule, and each one carries its position ---------------
  const wantedPhotos = new Map();
  for (const ph of photoDocs) {
    if (!wantedPhotos.has(ph.postId)) wantedPhotos.set(ph.postId, new Set());
    wantedPhotos.get(ph.postId).add(ph.photoId);
  }
  const stalePhotoIds = [];
  for (const group of chunks([...wantedPhotos.keys()], 200)) {
    const docs = await Photo
      .find({ postId: { $in: group.map((id) => oid(id, 'Photo.postId')) } }, { projection: { _id: 1, photoId: 1, postId: 1 } })
      .toArray();
    for (const doc of docs) {
      if (!wantedPhotos.get(String(doc.postId))?.has(String(doc.photoId ?? doc._id))) stalePhotoIds.push(doc._id);
    }
  }
  console.log(`  Photo: ${photoDocs.length} to write, ${stalePhotoIds.length} old rows to remove`);

  if (commit) {
    if (stalePhotoIds.length) await Photo.deleteMany({ _id: { $in: stalePhotoIds } });
    for (const group of chunks(photoDocs, 500)) {
      await Photo.bulkWrite(group.map((ph) => {
        const _id = oid(ph.photoId, 'Photo.photoId');
        return {
          replaceOne: {
            filter: { _id },
            replacement: {
              _id,
              photoId: ph.photoId,
              postId: oid(ph.postId, 'Photo.postId'),
              url: ph.url,
              caption: ph.caption,
              position: ph.position,
            },
            upsert: true,
          },
        };
      }));
    }
  }

  // 5. itineraries and their steps ---------------------------------------
  if (plans.length) {
    const planIds = plans.map((p) => p.itineraryId);
    const existingPlans = await Itinerary
      .find({ _id: { $in: planIds.map((id) => oid(id, 'Itinerary.itineraryId')) } }, { projection: { _id: 1 } })
      .toArray();
    const existingPlanSet = new Set(existingPlans.map((doc) => String(doc._id)));
    const newPlans = planIds.filter((id) => !existingPlanSet.has(id)).length;
    console.log(`  Itinerary: ${newPlans} new, ${planIds.length - newPlans} updated`);

    const wantedSteps = new Set(planSteps.map((s) => s.stepId));
    const existingSteps = await ItineraryStep
      .find({ itineraryId: { $in: planIds.map((id) => oid(id, 'ItineraryStep.itineraryId')) } }, { projection: { _id: 1, stepId: 1 } })
      .toArray();
    const staleStepIds = existingSteps
      .filter((doc) => !wantedSteps.has(String(doc.stepId ?? doc._id)))
      .map((doc) => doc._id);
    console.log(`  ItineraryStep: ${planSteps.length} to write, ${staleStepIds.length} old rows to remove`);

    if (commit) {
      for (const group of chunks(plans, 200)) {
        await Itinerary.bulkWrite(group.map((plan) => {
          const _id = oid(plan.itineraryId, 'Itinerary.itineraryId');
          return {
            replaceOne: {
              filter: { _id },
              replacement: {
                _id,
                itineraryId: plan.itineraryId,
                authorId: oid(plan.authorId, 'Itinerary.authorId'),
                cityId: oid(plan.cityId, 'Itinerary.cityId'),
                title: plan.title,
                totalCost: plan.totalCost,
                datePosted: new Date(plan.datePosted),
              },
              upsert: true,
            },
          };
        }));
      }

      if (staleStepIds.length) await ItineraryStep.deleteMany({ _id: { $in: staleStepIds } });
      for (const group of chunks(planSteps, 500)) {
        await ItineraryStep.bulkWrite(group.map((step) => {
          const _id = oid(step.stepId, 'ItineraryStep.stepId');
          return {
            replaceOne: {
              filter: { _id },
              replacement: {
                _id,
                stepId: step.stepId,
                itineraryId: oid(step.itineraryId, 'ItineraryStep.itineraryId'),
                stepOrder: step.stepOrder,
                placeName: step.placeName,
                visitTime: step.visitTime,
                cost: step.cost,
                description: step.description,
              },
              upsert: true,
            },
          };
        }));
      }
    }
  }

  // 6. the indexes the AI Assistant reads through ------------------------
  if (commit) {
    await CostItem.createIndex({ postId: 1 });
    await Photo.createIndex({ postId: 1, position: 1 });
    await OutingPost.createIndex({ cityId: 1, visitorsAverageRating: -1 });
    await Itinerary.createIndex({ cityId: 1, datePosted: -1 });
    await ItineraryStep.createIndex({ itineraryId: 1, stepOrder: 1 });
  }

  const totalCities = await City.countDocuments();
  const totalPosts = await OutingPost.countDocuments();
  const totalPlans = await Itinerary.countDocuments();
  console.log(`\n  Now in MongoDB: ${totalCities} cities, ${totalPosts} outings, ${totalPlans} itineraries`);
  console.log(commit ? '  Done. Written to MongoDB.\n' : '\n  Dry run finished. Run again with --commit to write.\n');
} finally {
  await client.close();
}
