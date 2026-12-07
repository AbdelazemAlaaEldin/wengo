import express from 'express';

import { detectLanguage, runAssistantTurn } from '../ai/agent.js';
import { cityLabel } from '../data/cities.js';
import { dayKey } from '../services/limit.js';
import { buildHistory, makeMessage } from '../services/chats.js';

const MAX_MESSAGE_LENGTH = 2000;

export function createChatRouter({ config, repo, client, runTool, systemPrompt }) {
  const router = express.Router();

  /**
   * POST /api/ai/chat
   * body: { message: string, chatId?: string }
   * -> { chatId, reply, cards[], itineraries[], usage{used,limit,remaining}, model, dryRun }
   * cards[]       place cards (from showOutingCards)
   * itineraries[] day-plan cards (from searchItineraries), each with its stops
   */
  router.post('/chat', async (req, res) => {
    const message = typeof req.body?.message === 'string' ? req.body.message.trim() : '';
    if (!message) {
      res.status(400).json({ error: 'empty_message', message: 'Send a JSON body like {"message": "..."}.' });
      return;
    }
    if (message.length > MAX_MESSAGE_LENGTH) {
      res.status(400).json({ error: 'message_too_long', message: `Keep the message under ${MAX_MESSAGE_LENGTH} characters.` });
      return;
    }

    const requestedChatId = req.body?.chatId ? String(req.body.chatId) : null;
    let chat = null;
    if (requestedChatId) {
      chat = await repo.getChat(requestedChatId);
      if (!chat || String(chat.userId) !== req.userId) {
        res.status(404).json({ error: 'chat_not_found', message: 'No chat with that id for this user.' });
        return;
      }
    }

    const day = dayKey(new Date(), config.ai.dayTimeZone);
    const limit = await repo.getDailyLimit();
    const used = await repo.incrementUsage(req.userId, day);

    if (used > limit) {
      await repo.decrementUsage(req.userId, day);
      res.status(429).json({
        error: 'daily_limit_reached',
        message: `The AI Assistant allows ${limit} messages a day. Try again tomorrow.`,
        usage: { used: limit, limit, remaining: 0 },
      });
      return;
    }

    let userCity = null;
    if (req.user?.cityId) {
      const cityNames = await repo.cityNamesById();
      userCity = cityLabel(cityNames.get(String(req.user.cityId)), detectLanguage(message));
    }

    let turn;
    try {
      turn = await runAssistantTurn({
        config,
        client,
        runTool,
        systemPrompt,
        history: buildHistory(chat, config.ai.historyMessages),
        userText: message,
        today: day,
        userCity,
      });
    } catch (error) {
      // The answer never reached the user, so the message is not counted.
      await repo.decrementUsage(req.userId, day);
      throw error;
    }

    if (!chat) chat = await repo.createChat(req.userId);
    await repo.appendMessages(chat.chatId, [
      makeMessage('USER', message),
      makeMessage('AI', turn.reply),
    ]);

    const body = {
      chatId: chat.chatId,
      reply: turn.reply,
      cards: turn.cards,
      itineraries: turn.itineraries ?? [],
      usage: { used, limit, remaining: Math.max(limit - used, 0) },
      model: client.model,
      dryRun: client.dryRun,
    };

    if (config.debug || client.dryRun) {
      body.debug = { requests: turn.requests };
    }

    res.json(body);
  });

  /** GET /api/ai/chats/:chatId -> the stored conversation. */
  router.get('/chats/:chatId', async (req, res) => {
    const chat = await repo.getChat(req.params.chatId);
    if (!chat || String(chat.userId) !== req.userId) {
      res.status(404).json({ error: 'chat_not_found', message: 'No chat with that id for this user.' });
      return;
    }
    res.json({
      chatId: chat.chatId,
      startedAt: chat.startedAt ?? null,
      lastUsedAt: chat.lastUsedAt ?? null,
      messages: chat.messages,
    });
  });

  return router;
}
