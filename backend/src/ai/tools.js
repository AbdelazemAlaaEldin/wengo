/**
 * The one tool the assistant has: search the OutingPost collection.
 *
 * Every argument maps to a field that exists in the Data Dictionary
 * (sheet "OutingPost"), so the model can only filter on real data:
 *   city              -> City.nameEn / nameAr, then OutingPost.cityId
 *   keyword           -> name / title / description / review, in both languages
 *   vibes             -> vibes (the 13 allowed values)
 *   maxCostPerPerson  -> costPerPerson
 *   maxTotalCost      -> totalCost
 *   kidFriendly       -> isKidFriendly
 *   minRating         -> visitorsAverageRating
 *   limit             -> how many documents come back (never a field)
 */

import { canonicalCityName, CITY_NAMES, cityLabel } from '../data/cities.js';
import { toCard, toItineraryCard, toModelOuting } from '../data/cards.js';

export const VIBES = [
  'Chill', 'Lively', 'Romantic', 'Adventure', 'Nature', 'Historic', 'Foodie',
  'Shopping', 'Nightlife', 'Beach', 'Desert', 'Local', 'Sports',
];

export const searchOutingsDeclaration = {
  name: 'searchOutings',
  description:
    'Search the outings (real places other Wengo users have posted about) by city, budget, vibes, '
    + 'keyword, kid friendliness and rating. Use it for any question about places, prices, '
    + 'recommendations or what to do in a city. Returns the matching outings with their real fields, '
    + 'ordered best first. If it returns nothing, the app has no outing that fits.',
  parameters: {
    type: 'OBJECT',
    properties: {
      city: {
        type: 'STRING',
        description: 'Governorate: Cairo, Giza, Alexandria or Beni Suef. Leave empty to search every city.',
      },
      keyword: {
        type: 'STRING',
        description:
          'Words to look for in the place name, title, area, description or review (for example '
          + '"قلعة" or "museum"). The search matches Arabic and English text, so pass the words in the '
          + "user's own language. Leave empty for no text filter.",
      },
      vibes: {
        type: 'ARRAY',
        items: { type: 'STRING', enum: VIBES },
        description: 'Vibes to filter by, 1 to 3. An outing matches if it has any of them.',
      },
      maxCostPerPerson: {
        type: 'NUMBER',
        description:
          'The most one person may pay, in whole Egyptian pounds. Use this for a budget like '
          + '"less than 200 pounds" when the user means per person.',
      },
      maxTotalCost: {
        type: 'NUMBER',
        description:
          'The most the whole group may pay, in whole Egyptian pounds. Use this only when the user '
          + 'gives a budget for the whole outing.',
      },
      kidFriendly: {
        type: 'BOOLEAN',
        description: 'true keeps only outings marked as suitable for kids.',
      },
      minRating: {
        type: 'INTEGER',
        description: "Lowest visitors' average rating to accept, 1 to 5.",
      },
      limit: {
        type: 'INTEGER',
        description: 'How many outings to return, 1 to 10. Default 5.',
      },
    },
    required: [],
  },
};

export const showOutingCardsDeclaration = {
  name: 'showOutingCards',
  description:
    'Show outing cards under your reply. This is the only way a card appears on screen. Call it once, after '
    + 'searchOutings, with the postIds of the outings you are actually recommending - and only those. '
    + 'If nothing in the result fits the question, do not call it: no call means no cards.',
  parameters: {
    type: 'OBJECT',
    properties: {
      postIds: {
        type: 'ARRAY',
        items: { type: 'STRING' },
        description: 'postId of each outing to show, 1 to 5, in the order they should appear. Only ids returned by searchOutings in this same reply.',
      },
    },
    required: ['postIds'],
  },
};

export const searchItinerariesDeclaration = {
  name: 'searchItineraries',
  description:
    'Search the full-day itineraries: whole days other Wengo users planned, each with a title, a total cost, and '
    + 'the stops in order with a time and a cost each. Use it when the user wants to spend a whole day somewhere, '
    + 'asks what there is to do for a day, or asks for a plan. Do not use it for a question about one place: that '
    + 'is searchOutings. Returns the matching plans with their ordered stops. If it returns nothing, the app has no '
    + 'plan that fits.',
  parameters: {
    type: 'OBJECT',
    properties: {
      city: {
        type: 'STRING',
        description: 'Governorate: Cairo, Giza, Alexandria or Beni Suef. Leave empty to search every city.',
      },
      keyword: {
        type: 'STRING',
        description:
          'Words to look for in the plan title or in one of its stops (for example "sea" or "قلعة"). The search '
          + 'matches Arabic and English text, so pass the words in the user\'s own language.',
      },
      maxTotalCost: {
        type: 'NUMBER',
        description: 'The most the whole day may cost for one person, in whole Egyptian pounds.',
      },
      limit: {
        type: 'INTEGER',
        description: 'How many plans to return, 1 to 5. Default 3.',
      },
    },
    required: [],
  },
};

function cleanNumber(value) {
  if (value === undefined || value === null || value === '') return null;
  const n = Number(value);
  return Number.isFinite(n) ? n : null;
}

function cleanVibes(value) {
  if (value === undefined || value === null) return [];
  const list = Array.isArray(value) ? value : [value];
  const wanted = list
    .map((v) => VIBES.find((known) => known.toLowerCase() === String(v).toLowerCase()))
    .filter(Boolean);
  return [...new Set(wanted)];
}

/**
 * Runs one tool call for one reply.
 *
 * Three tools:
 *   searchOutings      - reads the OutingPost collection. Its result goes back to
 *                        the model; it never puts a card on the screen.
 *   showOutingCards    - the model names the postIds it is actually recommending,
 *                        and exactly those become the cards under the reply.
 *   searchItineraries  - reads Itinerary and ItineraryStep. The plans go back to
 *                        the model and come out again as `itineraries`, which the
 *                        app draws as day-plan cards.
 *
 * `state` is the reply's memory: it holds the outings found so far, so an id the
 * model invents - or one from an earlier reply - can never produce a card.
 */
export function createToolRunner({ repo, maxResults = 10 }) {
  return async function runTool(name, args = {}, state = { found: [] }) {
    if (!Array.isArray(state.found)) state.found = [];
    // The reply language decides which side of each bilingual field is read.
    const language = state.language === 'ar' ? 'ar' : 'en';

    if (name === showOutingCardsDeclaration.name) {
      const ids = Array.isArray(args.postIds) ? args.postIds.map((id) => String(id)) : [];
      const byId = new Map(state.found.map((card) => [String(card.postId), card]));
      const cards = [];
      for (const id of ids) {
        const card = byId.get(id);
        if (!card || cards.some((chosen) => String(chosen.postId) === id)) continue;
        cards.push(card);
        if (cards.length >= 5) break;
      }
      return {
        payload: {
          shown: cards.map((card) => card.postId),
          note: cards.length === 0 ? 'None of those ids came from searchOutings in this reply, so no card is shown.' : undefined,
        },
        cards,
      };
    }

    if (name === searchItinerariesDeclaration.name) {
      const cityName = args.city ? canonicalCityName(args.city) : null;
      if (args.city && !cityName) {
        return {
          payload: {
            error: `No city called "${args.city}". The app has ${CITY_NAMES.slice(0, -1).join(', ')} and ${CITY_NAMES[CITY_NAMES.length - 1]}.`,
            itineraries: [],
          },
          cards: [],
        };
      }

      const limit = Math.min(Math.max(Math.trunc(cleanNumber(args.limit) ?? 3), 1), maxResults);
      const filters = {
        cityName,
        keyword: typeof args.keyword === 'string' ? args.keyword.trim() || null : null,
        maxTotalCost: cleanNumber(args.maxTotalCost),
        limit,
      };

      const plans = await repo.searchItineraries(filters);
      const cityNames = await repo.cityNamesById();
      const cityOf = (plan) => cityLabel(cityNames.get(String(plan.cityId)), language);

      return {
        payload: {
          count: plans.length,
          filters: Object.fromEntries(Object.entries(filters).filter(([, v]) => v !== null && v !== '')),
          // The model reads this copy; the app draws the `itineraries` below.
          itineraries: plans.map((plan) => ({
            itineraryId: plan.itineraryId,
            title: plan.title,
            city: cityOf(plan),
            totalCost: plan.totalCost,
            stopCount: plan.steps.length,
            steps: plan.steps.map((step) => ({
              order: step.stepOrder,
              place: step.placeName,
              time: step.visitTime,
              cost: step.cost,
              description: step.description,
            })),
          })),
          next: plans.length
            ? 'The app draws this plan as a card under your reply, with every stop, its time and its cost already in it, '
              + 'so keep the reply to one or two lines: the plan title and the total. Do not list the stops again. '
              + 'Do not call showOutingCards for an itinerary.'
            : undefined,
        },
        cards: [],
        // The same plans, shaped for the app: the card under the reply.
        itineraries: plans.map((plan) => toItineraryCard(plan, { cityName: cityOf(plan) })),
      };
    }

    if (name !== searchOutingsDeclaration.name) {
      return {
        payload: { error: `Unknown tool "${name}". The tools are ${searchOutingsDeclaration.name}, ${searchItinerariesDeclaration.name} and ${showOutingCardsDeclaration.name}.` },
        cards: [],
      };
    }

    const cityName = args.city ? canonicalCityName(args.city) : null;
    if (args.city && !cityName) {
      return {
        payload: {
          error: `No city called "${args.city}". The app has ${CITY_NAMES.slice(0, -1).join(', ')} and ${CITY_NAMES[CITY_NAMES.length - 1]}.`,
          outings: [],
        },
        cards: [],
      };
    }

    const limit = Math.min(Math.max(Math.trunc(cleanNumber(args.limit) ?? 5), 1), maxResults);
    const filters = {
      cityName,
      keyword: typeof args.keyword === 'string' ? args.keyword.trim() || null : null,
      vibes: cleanVibes(args.vibes),
      maxCostPerPerson: cleanNumber(args.maxCostPerPerson),
      maxTotalCost: cleanNumber(args.maxTotalCost),
      kidFriendly: args.kidFriendly === true ? true : null,
      minRating: cleanNumber(args.minRating),
      limit,
    };

    const posts = await repo.searchOutings(filters);
    const covers = await repo.getCoverPhotos(posts.map((post) => post.postId));
    const cityNames = await repo.cityNamesById();

    const cards = posts.map((post) => toCard(post, {
      cityName: cityLabel(cityNames.get(post.cityId), language),
      coverPhotoUrl: covers.get(post.postId) ?? null,
      language,
    }));

    for (const card of cards) {
      if (!state.found.some((seen) => String(seen.postId) === String(card.postId))) state.found.push(card);
    }

    return {
      payload: {
        count: cards.length,
        filters: Object.fromEntries(Object.entries(filters).filter(([, v]) => v !== null && v !== '' && !(Array.isArray(v) && v.length === 0))),
        outings: posts.map((post) => toModelOuting(post, {
          cityName: cityLabel(cityNames.get(post.cityId), language),
          language,
        })),
        next: cards.length ? 'To show cards, call showOutingCards with the postIds you recommend.' : undefined,
      },
      cards: [],
    };
  };
}
