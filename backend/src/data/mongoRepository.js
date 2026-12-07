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

  const BASE_SORT = { visitorsAverageRating: -1, ratingsCount: -1, datePosted: -1 };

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

    async getDailyLimit() {
      const settings = await appSettings.findOne({});
      const limit = Number(settings?.aiDailyMessageLimit);
      return Number.isFinite(limit) && limit > 0 ? limit : config.ai.defaultDailyLimit;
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
