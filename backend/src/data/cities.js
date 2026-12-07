/**
 * The four governorates Wengo covers: Cairo, Giza, Alexandria and Beni Suef.
 * The model gets whatever the user typed, in Arabic or English, so the tool
 * maps it back to the canonical name stored in City.nameEn before querying.
 *
 * A City document carries nameEn and nameAr. The old rows carry a single
 * `name`; cityLabel() falls back to it, so both shapes render.
 */

export const CITY_NAMES = ['Cairo', 'Giza', 'Alexandria', 'Beni Suef'];

const ALIASES = {
  Cairo: [
    'cairo', 'cairo city', 'greater cairo', 'cairo governorate',
    'القاهرة', 'القاهره', 'كايرو', 'قاهرة', 'القاهرة الكبرى',
  ],
  Giza: [
    'giza', 'gizah', 'el giza', 'giza governorate',
    'الجيزة', 'الجيزه', 'جيزة', 'جيزه', 'الچيزة',
  ],
  Alexandria: [
    'alexandria', 'alex', 'alexanderia', 'الاسكندرية', 'الإسكندرية', 'اسكندرية', 'اسكندريه', 'الاسكندريه', 'اسكندريا',
  ],
  'Beni Suef': [
    'beni suef', 'benisuef', 'beni sweif', 'bani suef', 'بني سويف', 'بنى سويف', 'بني سويف', 'بنيسويف',
  ],
};

/** Lowercase, drop Arabic diacritics and tatweel, and unify alef/ya/ta-marbuta forms. */
export function normalizeText(input) {
  return String(input ?? '')
    .toLowerCase()
    .replace(/[\u064B-\u0652\u0670\u0640]/g, '') // harakat and tatweel
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/\s+/g, ' ')
    .trim();
}

const LOOKUP = new Map();
for (const [canonical, aliases] of Object.entries(ALIASES)) {
  for (const alias of [canonical, ...aliases]) LOOKUP.set(normalizeText(alias), canonical);
}

/** Returns "Cairo" / "Giza" / "Alexandria" / "Beni Suef", or null when the text names no known city. */
export function canonicalCityName(input) {
  if (!input) return null;
  return LOOKUP.get(normalizeText(input)) ?? null;
}

/**
 * The city name to show the user, in their language, with a fallback to the
 * other language and then to the old single-name rows.
 *
 * Accepts the object cityNamesById() returns, or a plain string.
 */
export function cityLabel(city, language = 'en') {
  if (!city) return null;
  if (typeof city === 'string') return city || null;

  const en = city.nameEn ?? city.name ?? null;
  const ar = city.nameAr ?? null;
  const first = language === 'ar' ? ar : en;
  return first || en || ar || null;
}
