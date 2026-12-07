/**
 * In-memory data source: the sample outings and cities from the project's test
 * data, loaded from JSON. No database, no setup, so the project runs and the
 * test passes on a fresh machine. Chats and the daily counter live in memory
 * and disappear when the process stops.
 *
 * Same interface as mongoRepository.js, including the bilingual text fields:
 * a sample row may carry nameEn/nameAr and the old rows carry placeName.
 */

import fs from 'node:fs';

function readSample(name) {
  return JSON.parse(fs.readFileSync(new URL(`./sample/${name}`, import.meta.url), 'utf8'));
}

export async function createMemoryRepository(config) {
  const outings = readSample('outings.json');
  const cities = readSample('cities.json');
  const sampleItineraries = readSample('itineraries.json');
  const plans = sampleItineraries.itineraries ?? [];
  const planSteps = sampleItineraries.itinerarySteps ?? [];

  const cityIdByName = new Map();
  for (const city of cities) {
    for (const name of [city.nameEn, city.nameAr, city.name]) {
      if (name) cityIdByName.set(name, city.cityId);
    }
  }

  const cityById = new Map(cities.map((city) => [city.cityId, {
    nameEn: city.nameEn ?? city.name ?? null,
    nameAr: city.nameAr ?? null,
    name: city.name ?? null,
  }]));

  const TEXT_FIELDS = [
    'nameEn', 'nameAr', 'placeName',
    'titleEn', 'titleAr', 'title',
    'areaEn', 'areaAr', 'area',
    'descriptionEn', 'descriptionAr', 'description',
    'reviewEn', 'reviewAr', 'review',
  ];
  const NAME_FIELDS = ['nameEn', 'nameAr', 'placeName'];

  const chats = new Map();
  const usage = new Map();
  let chatSeq = 0;

  const usageKey = (userId, dayKey) => `${userId}|${dayKey}`;

  function hitsField(post, fields, needle) {
    return fields.some((field) => {
      const value = post[field];
      return typeof value === 'string' && value.toLowerCase().includes(needle);
    });
  }

  function keywordHits(post, needle) {
    return hitsField(post, TEXT_FIELDS, needle);
  }

  function nameHits(post, needle) {
    return hitsField(post, NAME_FIELDS, needle);
  }

  return {
    mode: 'memory',

    async close() {},

    // Memory mode does not check the User collection; the id format is checked
    // by the auth middleware and the real lookup happens against MongoDB.
    async findUser() {
      return null;
    },

    // The MongoDB source creates a guest User on first sight. Nothing to create
    // here, but the method exists so the middleware can call it either way.
    async ensureUser() {
      return null;
    },

    async cityNamesById() {
      return new Map(cityById);
    },

    async searchOutings(filters = {}) {
      const cityId = filters.cityName ? cityIdByName.get(filters.cityName) : null;
      // The bundled sample covers two governorates. A city it does not carry must
      // come back empty, never fall through to every outing in the file.
      if (filters.cityName && !cityId) return [];
      const keyword = filters.keyword?.toLowerCase() ?? null;

      const rows = outings.filter((post) => {
        if (cityId && post.cityId !== cityId) return false;
        if (filters.vibes?.length && !filters.vibes.some((vibe) => (post.vibes ?? []).includes(vibe))) return false;
        if (typeof filters.maxCostPerPerson === 'number' && post.costPerPerson > filters.maxCostPerPerson) return false;
        if (typeof filters.maxTotalCost === 'number' && post.totalCost > filters.maxTotalCost) return false;
        if (filters.kidFriendly === true && post.isKidFriendly !== true) return false;
        if (typeof filters.minRating === 'number' && post.visitorsAverageRating < filters.minRating) return false;
        if (keyword && !keywordHits(post, keyword)) return false;
        return true;
      });

      rows.sort((a, b) => {
        if (keyword) {
          const aName = nameHits(a, keyword) ? 1 : 0;
          const bName = nameHits(b, keyword) ? 1 : 0;
          if (aName !== bName) return bName - aName;
        }
        return (b.visitorsAverageRating - a.visitorsAverageRating)
          || (b.ratingsCount - a.ratingsCount)
          || (new Date(b.datePosted) - new Date(a.datePosted));
      });

      return rows.slice(0, filters.limit ?? 5);
    },

    async searchItineraries(filters = {}) {
      const cityId = filters.cityName ? cityIdByName.get(filters.cityName) : null;
      if (filters.cityName && !cityId) return [];
      const keyword = filters.keyword?.toLowerCase() ?? null;

      const stepsFor = new Map();
      for (const step of planSteps) {
        const key = String(step.itineraryId);
        if (!stepsFor.has(key)) stepsFor.set(key, []);
        stepsFor.get(key).push(step);
      }

      const rows = plans.filter((plan) => {
        if (cityId && String(plan.cityId) !== String(cityId)) return false;
        if (typeof filters.maxTotalCost === 'number' && plan.totalCost > filters.maxTotalCost) return false;
        if (keyword) {
          const steps = stepsFor.get(String(plan.itineraryId)) ?? [];
          const inPlan = String(plan.title ?? '').toLowerCase().includes(keyword);
          const inSteps = steps.some((step) => ['placeName', 'description']
            .some((field) => typeof step[field] === 'string' && step[field].toLowerCase().includes(keyword)));
          if (!inPlan && !inSteps) return false;
        }
        return true;
      });

      rows.sort((a, b) => new Date(b.datePosted) - new Date(a.datePosted));

      return rows.slice(0, filters.limit ?? 3).map((plan) => ({
        itineraryId: String(plan.itineraryId),
        title: plan.title,
        cityId: String(plan.cityId),
        totalCost: plan.totalCost,
        datePosted: plan.datePosted,
        steps: [...(stepsFor.get(String(plan.itineraryId)) ?? [])]
          .sort((a, b) => a.stepOrder - b.stepOrder)
          .map((step) => ({
            stepOrder: step.stepOrder,
            placeName: step.placeName,
            visitTime: step.visitTime,
            cost: step.cost,
            description: step.description,
          })),
      }));
    },

    // The bundled sample has no Photo documents, so cards come back with a null
    // cover. Point DATA_SOURCE at MongoDB to get the real Cloudinary links.
    async getCoverPhotos() {
      return new Map();
    },

    async getDailyLimit() {
      return config.ai.defaultDailyLimit;
    },

    // Same shape as the MongoDB source returns, so /health answers the same way
    // whichever source is running.
    async limitInfo() {
      return { limit: config.ai.defaultDailyLimit, source: 'AI_DEFAULT_DAILY_LIMIT', docCount: 0 };
    },

    async getUsage(userId, dayKey) {
      return usage.get(usageKey(userId, dayKey)) ?? 0;
    },

    async incrementUsage(userId, dayKey) {
      const key = usageKey(userId, dayKey);
      const next = (usage.get(key) ?? 0) + 1;
      usage.set(key, next);
      return next;
    },

    async decrementUsage(userId, dayKey) {
      const key = usageKey(userId, dayKey);
      const next = Math.max((usage.get(key) ?? 0) - 1, 0);
      usage.set(key, next);
      return next;
    },

    async createChat(userId) {
      chatSeq += 1;
      const now = new Date();
      const chat = {
        chatId: `memory${String(chatSeq).padStart(18, '0')}`,
        userId,
        startedAt: now,
        lastUsedAt: now,
        messages: [],
      };
      chats.set(chat.chatId, chat);
      return chat;
    },

    async getChat(chatId) {
      return chats.get(chatId) ?? null;
    },

    async appendMessages(chatId, messages) {
      const chat = chats.get(chatId);
      if (!chat) return null;
      chat.messages.push(...messages);
      chat.lastUsedAt = new Date();
      return chat;
    },
  };
}
