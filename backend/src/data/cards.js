/**
 * An outing as the app shows it: a card.
 *
 * Every field below comes from the OutingPost document (Data Dictionary, sheet
 * "OutingPost") plus the city name from City and the cover photo from Photo.url
 * where position = 1. Nothing here is invented: the AI never fills a card
 * field, it only decides which outings to search for.
 *
 * The text fields are bilingual: nameEn/nameAr, titleEn/titleAr,
 * areaEn/areaAr, descriptionEn/descriptionAr, reviewEn/reviewAr. Every one of
 * them is nullable, so pickText() reads the field in the language of the
 * user's latest message, falls back to the other language, and finally to the
 * single-language field the old rows carry (placeName, title, ...).
 */

/** The text fields that exist in both languages, by their base name. */
export const BILINGUAL_FIELDS = ['name', 'title', 'area', 'description', 'review'];

/** The old single-language field each base name falls back to. */
const LEGACY_FIELD = {
  name: 'placeName',
  title: 'title',
  area: 'area',
  description: 'description',
  review: 'review',
};

/**
 * One text field in the user's language.
 *
 * @param {object} post     the OutingPost document
 * @param {string} base     name | title | area | description | review
 * @param {string} language 'ar' or 'en'
 * @returns {string|null}
 */
export function pickText(post, base, language = 'en') {
  const en = post?.[`${base}En`];
  const ar = post?.[`${base}Ar`];
  const legacy = post?.[LEGACY_FIELD[base] ?? base];

  const first = language === 'ar' ? ar : en;
  const second = language === 'ar' ? en : ar;

  for (const value of [first, second, legacy]) {
    if (typeof value === 'string' && value.trim()) return value;
  }
  return null;
}

export function toCard(post, { cityName = null, coverPhotoUrl = null, language = 'en' } = {}) {
  const placeName = pickText(post, 'name', language) ?? '';

  return {
    postId: post.postId,
    title: pickText(post, 'title', language) ?? placeName,
    placeName,
    city: cityName ?? null,
    costPerPerson: post.costPerPerson,
    totalCost: post.totalCost,
    numberOfPeople: post.numberOfPeople,
    vibes: Array.isArray(post.vibes) ? post.vibes : [],
    visitorsAverageRating: post.visitorsAverageRating,
    ratingsCount: post.ratingsCount,
    authorRating: post.authorRating,
    isKidFriendly: post.isKidFriendly,
    coverPhotoUrl: coverPhotoUrl ?? null,
    datePosted: post.datePosted instanceof Date ? post.datePosted.toISOString() : post.datePosted ?? null,
  };
}

/** The slice of an outing the model reads: enough to reason about, short enough to keep the prompt small. */
export function toModelOuting(post, { cityName = null, language = 'en' } = {}) {
  const placeName = pickText(post, 'name', language) ?? '';
  const review = pickText(post, 'review', language) ?? '';

  return {
    postId: post.postId,
    title: pickText(post, 'title', language) ?? placeName,
    placeName,
    area: pickText(post, 'area', language),
    city: cityName ?? null,
    costPerPerson: post.costPerPerson,
    totalCost: post.totalCost,
    numberOfPeople: post.numberOfPeople,
    vibes: Array.isArray(post.vibes) ? post.vibes : [],
    visitorsAverageRating: post.visitorsAverageRating,
    ratingsCount: post.ratingsCount,
    isKidFriendly: post.isKidFriendly,
    review: review.slice(0, 240),
  };
}

/**
 * An itinerary as the app shows it: a day-plan card.
 *
 * Itinerary and ItineraryStep have no per-language fields (Data Plan), so the
 * title, the place names and the notes are passed through exactly as stored: an
 * Arabic plan stays Arabic inside an English reply. Only the city name is
 * bilingual, and it comes from City, not from the model.
 */
export function toItineraryCard(plan, { cityName = null } = {}) {
  const steps = Array.isArray(plan?.steps) ? plan.steps : [];
  return {
    itineraryId: String(plan?.itineraryId ?? ''),
    title: plan?.title ?? '',
    city: cityName ?? null,
    totalCost: plan?.totalCost ?? 0,
    stopCount: steps.length,
    steps: steps.map((step) => ({
      order: step.stepOrder,
      place: step.placeName ?? '',
      time: step.visitTime ?? '',
      cost: step.cost ?? 0,
      description: step.description ?? '',
    })),
  };
}
