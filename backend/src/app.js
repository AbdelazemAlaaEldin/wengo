import fs from 'node:fs/promises';

import express from 'express';

import { createConfig } from './config.js';
import { createRepository } from './data/index.js';
import { GeminiError, createGeminiClient } from './ai/geminiClient.js';
import { createToolRunner } from './ai/tools.js';
import { createAuthMiddleware } from './auth.js';
import { createChatRouter } from './routes/chat.js';

async function loadSystemPrompt(file) {
  try {
    return await fs.readFile(file, 'utf8');
  } catch {
    throw new Error(`System prompt not found at ${file}. Set SYSTEM_PROMPT_FILE or keep prompts/system-prompt.md in place.`);
  }
}

export async function createApp(options = {}) {
  const config = createConfig(options.config);
  const repo = await createRepository(config);
  const systemPrompt = await loadSystemPrompt(config.promptFile);
  const client = createGeminiClient(config);
  const runTool = createToolRunner({ repo, maxResults: config.ai.maxSearchResults });

  const app = express();
  app.disable('x-powered-by');
  app.use(express.json({ limit: '128kb' }));

  // CORS for local development. The Flutter web build (flutter run -d chrome)
  // calls this API from http://localhost:<port>, which is a different origin, so
  // the browser sends a preflight OPTIONS request before the POST. Permissive
  // on purpose for development; tighten the origin before deploying.
  app.use((req, res, next) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'content-type, x-user-id');
    res.setHeader('Access-Control-Max-Age', '600');
    if (req.method === 'OPTIONS') {
      res.status(204).end();
      return;
    }
    next();
  });

  app.get('/health', async (req, res, next) => {
    try {
      const info = repo.limitInfo ? await repo.limitInfo() : null;
      res.json({
        ok: true,
        dataSource: repo.mode,
        model: client.model,
        dryRun: client.dryRun,
        dailyLimit: info?.limit ?? config.ai.defaultDailyLimit,
        dailyLimitSource: info?.source ?? `default (${repo.mode} mode)`,
        appSettingsDocs: info?.docCount ?? null,
      });
    } catch (error) {
      next(error);
    }
  });

  app.use('/api/ai', createAuthMiddleware(repo), createChatRouter({
    config, repo, client, runTool, systemPrompt,
  }));

  app.use((req, res) => {
    res.status(404).json({ error: 'not_found', message: `${req.method} ${req.path} is not a route.` });
  });

  // eslint-disable-next-line no-unused-vars
  app.use((err, req, res, next) => {
    if (err?.type === 'entity.parse.failed') {
      res.status(400).json({ error: 'bad_json', message: 'The request body is not valid JSON.' });
      return;
    }
    if (err instanceof GeminiError) {
      res.status(502).json({
        error: 'model_error',
        message: err.message,
        upstreamStatus: err.httpStatus,
        reason: err.reason ?? null,
      });
      return;
    }
    console.error('[error]', err);
    res.status(500).json({
      error: 'internal_error',
      message: config.nodeEnv === 'production' ? 'Something went wrong.' : String(err?.message ?? err),
    });
  });

  return { app, config, repo, client };
}
