/**
 * MongoDB data source (Atlas), database Wengo.
 *
 * Collection and field names are exactly the ones in the Data Plan / Data
 * Dictionary: User, City, OutingPost, Photo, AIChat, AIUsage, AppSettings.
 *
 * IDs: the dictionary says every PK is an ObjectId, but the test workbook
 * carries them as 24-character hex strings. A sheet imported straight into
 * Atlas leaves the hex string in a normal field (postId, userId, ...), while a
 * seed script writes it as _id. Every lookup here matches either form, so both
 * loading paths work.
 */

import { MongoClient, ObjectId } from 'mongodb';

const HEX24 = /^[0-9a-f]{24}$/i;

/**
 * The bilingual text fields, for the keyword search. A row carries either the
 * two-language pair (nameEn/nameAr, ...) or the single field the old rows have
 * (placeName, title, description, review), so the search looks in all of them
 * and a keyword in either language finds the row.
 */
const TEXT_FIELDS = [
  'nameEn', 'nameAr', 'placeName',
  'titleEn', 'titleAr', 'title',
  'areaEn', 'areaAr', 'area',
  'descriptionEn', 'descriptionAr', 'description',
  'reviewEn', 'reviewAr', 'review',
];

/** A place-name match sorts first (Data Plan, section 4). */
const NAME_FIELDS = ['nameEn', 'nameAr', 'placeName'];

const asObjectId = (value) => (HEX24.test(String(value)) ? new ObjectId(String(value)) : null);

function escapeRegex(text) {
  return String(text).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

/** { _id: ObjectId } or { field: "hex" }, whichever the document uses. */
function idFilter(field, id) {
  const value = String(id);
  const objectId = asObjectId(value);
  const options = [{ [field]: value }];
  if (objectId) options.unshift({ _id: objectId });
  return options.length === 1 ? options[0] : { $or: options };
}

/** All the forms an id can take inside an array field such as Photo.postId. */
function idValues(id) {
  const value = String(id);
  const objectId = asObjectId(value);
  return objectId ? [objectId, value] : [value];
}

function userDayFilter(userId, day) {
  return { userId: { $in: idValues(userId) }, day };
}

export async function createMongoRepository(config) {
  const client = new MongoClient(config.mongo.uri, { serverSelectionTimeoutMS: 10000 });
  await client.connect();
  const db = client.db(config.mongo.dbName);

  const outingPosts = db.collection('OutingPost');
  const photos = db.collection('Photo');
  const cities = db.collection('City');
  const users = db.collection('User');
  const aiChats = db.collection('AIChat');
  const aiUsage = db.collection('AIUsage');
  const appSettings = db.collection('AppSettings');
  const itineraries = db.collection('Itinerary');
  const itinerarySteps = db.collection('ItineraryStep');

  const BASE_SORT = { visitorsAverageRating: -1, ratingsCount: -1, datePosted: -1 };

  // The daily limit is read from AppSettings and cached for a short while, so an
  // edit in Atlas takes effect within a minute and without a restart. The newest
  // document that carries a usable number wins, so a second AppSettings document
  // left in the collection cannot shadow the value the admin just set.
  const LIMIT_CACHE_MS = 30 * 1000;
  let limitCache = null;

  async function readLimitInfo() {
    const docCount = await appSettings.countDocuments({});
    const docs = await appSettings
      .find({ aiDailyMessageLimit: { $exists: true } })
      .sort({ _id: -1 })
      .limit(10)
      .toArray();
    const found = docs
      .map((doc) => ({ id: String(doc._id), value: Number(doc.aiDailyMessageLimit) }))
      .find((entry) => Number.isFinite(entry.value) && entry.value > 0);
    if (!found) {
      return { limit: config.ai.defaultDailyLimit, source: 'AI_DEFAULT_DAILY_LIMIT', docCount };
    }
    return { limit: found.value, source: `AppSettings ${found.id}`, docCount };
  }

  async function currentLimitInfo() {
    if (!limitCache || Date.now() - limitCache.at > LIMIT_CACHE_MS) {
      limitCache = { at: Date.now(), info: await readLimitInfo() };
    }
    return limitCache.info;
  }

  async function findCity(cityName) {
    const exact = new RegExp(`^${escapeRegex(cityName)}$`, 'i');
    return cities.findOne({ $or: [{ nameEn: exact }, { nameAr: exact }, { name: exact }] });
  }

  async function readChat(chatId) {
    const doc = await aiChats.findOne(idFilter('chatId', chatId));
    if (!doc) return null;
    return {
      chatId: String(doc.chatId ?? doc._id),
      userId: String(doc.userId),
      startedAt: doc.startedAt,
      lastUsedAt: doc.lastUsedAt,
      messages: doc.messages ?? [],
    };
  }

  return {
    mode: 'mongo',

    async close() {
      await client.close();
    },

    async findUser(userId) {
      return users.findOne(idFilter('userId', userId));
    },

    // A User document for a visitor the database has not seen yet, created on
    // first sight. Idempotent: the filter is the _id, so a second call returns
    // the same document and two requests at the same moment cannot create two.
    // The seeded test user is untouched because findUser finds it first.
    async ensureUser(userId) {
      const objectId = asObjectId(userId);
      if (!objectId) return null;
      return users.findOneAndUpdate(
        { _id: objectId },
        {
          $setOnInsert: {
            username: `guest_${String(userId)}`,
            email: `${String(userId)}@guest.wengo.local`,
            passwordHash: '',
            googleId: '',
            name: 'Guest',
            language: 'EN',
            cityId: null,
            profilePhoto: '',
            emailVerified: false,
            createdAt: new Date(),
          },
        },
        { upsert: true, returnDocument: 'after' },
      );
    },

    // The city as { nameEn, nameAr, name }: the caller picks the language.
    async cityNamesById() {
      const docs = await cities.find({}, { projection: { cityId: 1, name: 1, nameEn: 1, nameAr: 1 } }).toArray();
      return new Map(docs.map((doc) => [String(doc.cityId ?? doc._id), {
        nameEn: doc.nameEn ?? doc.name ?? null,
        nameAr: doc.nameAr ?? null,
        name: doc.name ?? null,
      }]));
    },

    async searchOutings(filters = {}) {
      const limit = filters.limit ?? 5;
      const query = {};

      if (filters.cityName) {
        const city = await findCity(filters.cityName);
        if (!city) return [];
        query.cityId = { $in: idValues(city.cityId ?? city._id) };
      }
      if (filters.vibes?.length) query.vibes = { $in: filters.vibes };
      if (typeof filters.maxCostPerPerson === 'number') query.costPerPerson = { $lte: filters.maxCostPerPerson };
      if (typeof filters.maxTotalCost === 'number') query.totalCost = { $lte: filters.maxTotalCost };
      if (filters.kidFriendly === true) query.isKidFriendly = true;
      if (typeof filters.minRating === 'number') query.visitorsAverageRating = { $gte: filters.minRating };

      let docs;
      if (filters.keyword) {
        // The Data Plan puts a place-name match first, then rating, count, date.
        // Both languages are searched, so an Arabic keyword finds the Arabic row
        // and an English one finds the English row of the same place.
        const pattern = new RegExp(escapeRegex(filters.keyword), 'i');
        const namePatterns = NAME_FIELDS.map((field) => ({ [field]: pattern }));
        const textPatterns = TEXT_FIELDS.map((field) => ({ [field]: pattern }));
        const nameMatches = await outingPosts
          .find({ ...query, $or: namePatterns })
          .sort(BASE_SORT)
          .limit(limit)
          .toArray();
        const rest = nameMatches.length < limit
          ? await outingPosts
            .find({ ...query, $or: textPatterns, $nor: namePatterns })
            .sort(BASE_SORT)
            .limit(limit - nameMatches.length)
            .toArray()
          : [];
        docs = [...nameMatches, ...rest];
      } else {
        docs = await outingPosts.find(query).sort(BASE_SORT).limit(limit).toArray();
      }

      return docs.map((doc) => ({
        ...doc,
        postId: String(doc.postId ?? doc._id),
        cityId: String(doc.cityId),
      }));
    },

    async getCoverPhotos(postIds = []) {
      const values = postIds.flatMap((id) => idValues(id));
      if (values.length === 0) return new Map();

      const docs = await photos
        .find({ postId: { $in: values }, position: 1 }, { projection: { postId: 1, url: 1 } })
        .toArray();

      return new Map(docs.map((doc) => [String(doc.postId), doc.url]));
    },

    /**
     * The full-day itineraries: one Itinerary document plus its ItineraryStep
     * rows in stepOrder. This is a different thing from an outing post: an
     * outing is one place, an itinerary is a whole day with stops.
     *
     * Itinerary carries a single title (no titleEn/titleAr) and a step carries a
     * single placeName/description, exactly as the Data Dictionary has them, so
     * the text is returned as stored and never translated.
     */
    async searchItineraries(filters = {}) {
      const limit = filters.limit ?? 3;
      const query = {};

      if (filters.cityName) {
        const city = await findCity(filters.cityName);
        if (!city) return [];
        query.cityId = { $in: idValues(city.cityId ?? city._id) };
      }
      if (typeof filters.maxTotalCost === 'number') query.totalCost = { $lte: filters.maxTotalCost };

      if (filters.keyword) {
        // A keyword may name the plan ("sea day") or one of its stops ("citadel"),
        // so the steps are searched too and their plans are added to the match.
        const pattern = new RegExp(escapeRegex(filters.keyword), 'i');
        const stepHits = await itinerarySteps
          .find({ $or: [{ placeName: pattern }, { description: pattern }] }, { projection: { itineraryId: 1 } })
          .limit(500)
          .toArray();
        const planIds = [...new Set(stepHits.map((doc) => String(doc.itineraryId)))];
        const idOptions = planIds.flatMap((id) => idValues(id));
        query.$or = idOptions.length
          ? [{ title: pattern }, { itineraryId: { $in: idOptions } }]
          : [{ title: pattern }];
      }

      const docs = await itineraries.find(query).sort({ datePosted: -1 }).limit(limit).toArray();
      if (docs.length === 0) return [];

      const planIds = docs.map((doc) => String(doc.itineraryId ?? doc._id));
      const steps = await itinerarySteps
        .find({ itineraryId: { $in: planIds.flatMap((id) => idValues(id)) } })
        .sort({ stepOrder: 1 })
        .toArray();

      const byPlan = new Map();
      for (const step of steps) {
        const key = String(step.itineraryId);
        if (!byPlan.has(key)) byPlan.set(key, []);
        byPlan.get(key).push({
          stepOrder: step.stepOrder,
          placeName: step.placeName,
          visitTime: step.visitTime,
          cost: step.cost,
          description: step.description,
        });
      }

      return docs.map((doc) => {
        const itineraryId = String(doc.itineraryId ?? doc._id);
        return {
          itineraryId,
          title: doc.title,
          cityId: String(doc.cityId),
          totalCost: doc.totalCost,
          datePosted: doc.datePosted,
          steps: byPlan.get(itineraryId) ?? [],
        };
      });
    },

    async getDailyLimit() {
      const info = await currentLimitInfo();
      return info.limit;
    },

    // The limit the assistant is using right now, read fresh. /health reports
    // it, so an Atlas edit can be confirmed in one click.
    limitInfo() {
      return readLimitInfo();
    },

    async getUsage(userId, dayKey) {
      const doc = await aiUsage.findOne(userDayFilter(userId, new Date(`${dayKey}T00:00:00.000Z`)));
      return doc?.messageCount ?? 0;
    },

    async incrementUsage(userId, dayKey) {
      const day = new Date(`${dayKey}T00:00:00.000Z`);
      const existing = await aiUsage.findOne(userDayFilter(userId, day));
      if (existing) {
        const updated = await aiUsage.findOneAndUpdate({ _id: existing._id }, { $inc: { messageCount: 1 } }, { returnDocument: 'after' });
        return updated?.messageCount ?? (existing.messageCount ?? 0) + 1;
      }

      try {
        await aiUsage.insertOne({ userId: asObjectId(userId) ?? String(userId), day, messageCount: 1 });
        return 1;
      } catch (error) {
        // Someone inserted the same (userId, day) at the same moment: count on theirs.
        if (error?.code === 11000) {
          const updated = await aiUsage.findOneAndUpdate(userDayFilter(userId, day), { $inc: { messageCount: 1 } }, { returnDocument: 'after' });
          return updated?.messageCount ?? 1;
        }
        throw error;
      }
    },

    async decrementUsage(userId, dayKey) {
      const day = new Date(`${dayKey}T00:00:00.000Z`);
      const updated = await aiUsage.findOneAndUpdate(
        { ...userDayFilter(userId, day), messageCount: { $gt: 0 } },
        { $inc: { messageCount: -1 } },
        { returnDocument: 'after' },
      );
      return updated?.messageCount ?? 0;
    },

    async createChat(userId) {
      const now = new Date();
      const doc = { userId: asObjectId(userId) ?? String(userId), startedAt: now, lastUsedAt: now, messages: [] };
      const result = await aiChats.insertOne(doc);
      return { chatId: result.insertedId.toString(), userId: String(userId), messages: [] };
    },

    async getChat(chatId) {
      return readChat(chatId);
    },

    async appendMessages(chatId, messages) {
      await aiChats.updateOne(
        idFilter('chatId', chatId),
        { $push: { messages: { $each: messages } }, $set: { lastUsedAt: new Date() } },
      );
      return readChat(chatId);
    },
  };
}
