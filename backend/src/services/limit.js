/**
 * The 30-messages-a-day rule.
 *
 * AIUsage holds one document per user per day (unique on userId + day) and the
 * limit is read from AppSettings.aiDailyMessageLimit, so the Admin can change
 * it in the database without touching code (Data Plan 3.14 / 3.15).
 *
 * The counter is incremented before the model is called and given back if the
 * call fails, so two requests at the same time cannot slip past the limit and
 * a failed answer does not cost the user a message.
 */

/** The calendar day in the app's timezone, as YYYY-MM-DD. */
export function dayKey(date = new Date(), timeZone = 'Africa/Cairo') {
  // en-CA formats as YYYY-MM-DD.
  return new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(date);
}
