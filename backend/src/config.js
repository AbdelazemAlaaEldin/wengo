import 'dotenv/config';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const ROOT_DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

function num(value, fallback) {
  const n = Number(value);
  return Number.isFinite(n) ? n : fallback;
}

function bool(value, fallback) {
  if (value === undefined || value === '') return fallback;
  return ['1', 'true', 'yes', 'on'].includes(String(value).toLowerCase());
}

function merge(base, overrides) {
  const out = { ...base };
  for (const [key, value] of Object.entries(overrides ?? {})) {
    if (value && typeof value === 'object' && !Array.isArray(value) && base[key] && typeof base[key] === 'object') {
      out[key] = merge(base[key], value);
    } else {
      out[key] = value;
    }
  }
  return out;
}

/**
 * Builds the runtime config from environment variables.
 * Tests and scripts pass `overrides` instead of touching process.env.
 */
export function createConfig(overrides = {}) {
  const env = process.env;
  const dataSource = (env.DATA_SOURCE || (env.MONGODB_URI ? 'mongo' : 'memory')).toLowerCase();

  const base = {
    rootDir: ROOT_DIR,
    nodeEnv: env.NODE_ENV || 'development',
    port: num(env.PORT, 3000),
    dataSource,
    mongo: {
      uri: env.MONGODB_URI || '',
      dbName: env.MONGODB_DB || 'Wengo',
    },
    gemini: {
      apiKey: env.GEMINI_API_KEY || '',
      // The model the team picked: Gemini 3.5 Flash-Lite (free tier, function calling).
      model: env.GEMINI_MODEL || 'gemini-3.5-flash-lite',
      baseUrl: env.GEMINI_BASE_URL || 'https://generativelanguage.googleapis.com/v1beta',
      maxOutputTokens: num(env.GEMINI_MAX_OUTPUT_TOKENS, 900),
      temperature: num(env.GEMINI_TEMPERATURE, 0.6),
      timeoutMs: num(env.GEMINI_TIMEOUT_MS, 30000),
    },
    ai: {
      dayTimeZone: env.AI_DAY_TIMEZONE || 'Africa/Cairo',
      defaultDailyLimit: num(env.AI_DEFAULT_DAILY_LIMIT, 30),
      historyMessages: num(env.AI_HISTORY_MESSAGES, 20),
      maxToolRounds: num(env.AI_MAX_TOOL_ROUNDS, 3),
      maxSearchResults: num(env.AI_MAX_SEARCH_RESULTS, 10),
    },
    promptFile: env.SYSTEM_PROMPT_FILE || path.join(ROOT_DIR, 'prompts', 'system-prompt.md'),
    // Dry mode: no Gemini call, no key needed. It prints the exact request it would send
    // and replays a recorded model turn so the rest of the pipeline runs for real.
    dryRun: bool(env.DRY_RUN, false) || !env.GEMINI_API_KEY,
    dryRunToolArgs: {
      city: env.DRY_TOOL_CITY || 'Alexandria',
      maxCostPerPerson: num(env.DRY_TOOL_MAX_COST_PER_PERSON, 200),
      limit: 5,
    },
    debug: bool(env.DEBUG, false),
  };

  return merge(base, overrides);
}
