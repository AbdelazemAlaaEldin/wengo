/**
 * One assistant turn: send the message, let the model call searchOutings as
 * many times as it needs, and stop when it answers in text.
 *
 * The conversation we send back to Gemini is the AIChat document's messages
 * (sender USER -> role "user", sender AI -> role "model"), capped so a long
 * chat does not grow the request without limit.
 */

import { searchItinerariesDeclaration, searchOutingsDeclaration, showOutingCardsDeclaration } from './tools.js';

function isArabic(text) {
  return /[\u0600-\u06FF]/.test(String(text ?? ''));
}

/**
 * The language of the reply, decided by the user's latest message: 'ar' when it
 * carries Arabic script, 'en' otherwise. The tool uses it to read the side of
 * each bilingual field the user can read.
 */
export function detectLanguage(text) {
  return isArabic(text) ? 'ar' : 'en';
}

/** Text that points the user at a card. */
const CARD_REFERENCE = /(card|\u0643\u0627\u0631\u062a|\u0643\u0631\u0648\u062a|\u0628\u0637\u0627\u0642)/i;

function mentionsCard(text) {
  return CARD_REFERENCE.test(String(text ?? ''));
}

/** Drops the sentences that point at a card nothing put on the screen. */
export function stripCardSentences(text) {
  const sentences = String(text ?? '').split(/(?<=[.!?\u061F\u06D4\n])/);
  return sentences
    .filter((sentence) => !mentionsCard(sentence))
    .join('')
    .replace(/\n{2,}/g, '\n')
    .trim();
}

const CARD_RETRY_INSTRUCTION =
  'You wrote that a card is under the reply, but you did not call showOutingCards, so no card appears. '
  + 'Either call showOutingCards now with the postIds of the outings you are recommending, '
  + 'or answer again without mentioning any card at all.';

export function buildSystemInstruction(systemPrompt, { today, userCity, language } = {}) {
  const lines = [systemPrompt.trim(), '', '## Runtime context'];
  if (today) lines.push(`Today's date: ${today}.`);
  if (userCity) lines.push(`The user's city: ${userCity}.`);
  if (language) {
    lines.push(language === 'ar'
      ? "The user's latest message is in Arabic: reply in Egyptian Arabic."
      : "The user's latest message is in English: reply in English.");
  }
  return lines.join('\n');
}

/** AIChat messages -> Gemini contents. */
export function toContents(messages = []) {
  return messages
    .filter((m) => m && typeof m.text === 'string' && m.text.trim())
    .map((m) => ({
      role: m.sender === 'AI' ? 'model' : 'user',
      parts: [{ text: m.text }],
    }));
}

/** How many day-plan cards one reply may put on the screen. */
const MAX_ITINERARY_CARDS = 3;

function dedupeCards(cards, max) {
  const seen = new Set();
  const out = [];
  for (const card of cards) {
    if (seen.has(card.postId)) continue;
    seen.add(card.postId);
    out.push(card);
    if (out.length >= max) break;
  }
  return out;
}

function dedupeItineraries(plans, max) {
  const seen = new Set();
  const out = [];
  for (const plan of plans) {
    if (seen.has(plan.itineraryId)) continue;
    seen.add(plan.itineraryId);
    out.push(plan);
    if (out.length >= max) break;
  }
  return out;
}

export async function runAssistantTurn({
  config,
  client,
  runTool,
  systemPrompt,
  history = [],
  userText,
  today,
  userCity,
}) {
  const contents = [...toContents(history), { role: 'user', parts: [{ text: userText }] }];
  const language = detectLanguage(userText);
  const body = {
    systemInstruction: { parts: [{ text: buildSystemInstruction(systemPrompt, { today, userCity, language }) }] },
    contents,
    tools: [{ functionDeclarations: [searchOutingsDeclaration, searchItinerariesDeclaration, showOutingCardsDeclaration] }],
    generationConfig: {
      temperature: config.gemini.temperature,
      maxOutputTokens: config.gemini.maxOutputTokens,
      // Replies are short recommendations, not reasoning tasks: keep the
      // model's thinking minimal so the first token comes back fast.
      thinkingConfig: { thinkingLevel: 'low' },
    },
  };

  const arabic = isArabic(userText);
  const fallback = arabic
    ? 'معلش، مقدرتش أكمّل الرد دلوقتي. جرّب تسأل تاني.'
    : "Sorry, I couldn't finish that answer. Try asking again.";

  // Cards come from showOutingCards only: the model has to name the outings it
  // is recommending, so a passing mention never puts a card on the screen.
  const state = { found: [], language };
  const shownCards = [];
  const shownItineraries = [];
  const requests = [];
  let lastText = '';
  let cardRetryUsed = false;

  // One extra round is allowed when the reply has to be redone for pointing at a
  // card that was never shown.
  for (let round = 0; round <= config.ai.maxToolRounds + (cardRetryUsed ? 1 : 0); round += 1) {
    const response = await client.generate(body, requests);
    const candidate = response.candidates?.[0];

    if (!candidate) {
      const blocked = response.promptFeedback?.blockReason;
      if (blocked) {
        return {
          reply: arabic ? 'مش هقدر أرد على السؤال ده.' : "I can't answer that one.",
          cards: [],
          itineraries: [],
          requests,
          blocked: true,
        };
      }
      return {
        reply: lastText || fallback,
        cards: dedupeCards(shownCards, config.ai.maxSearchResults),
        itineraries: dedupeItineraries(shownItineraries, MAX_ITINERARY_CARDS),
        requests,
      };
    }

    const parts = candidate.content?.parts ?? [];
    const calls = parts.map((part) => part.functionCall).filter(Boolean);
    const text = parts.filter((part) => typeof part.text === 'string').map((part) => part.text).join('\n').trim();
    if (text) lastText = text;

    if (calls.length === 0) {
      const reply = text || fallback;

      // An answer that points at a card which was never shown is not shipped:
      // ask for it again once, and strip the promise if the model still forgets.
      if (shownCards.length === 0 && mentionsCard(reply)) {
        if (!cardRetryUsed) {
          cardRetryUsed = true;
          contents.push({ role: 'model', parts });
          contents.push({ role: 'user', parts: [{ text: CARD_RETRY_INSTRUCTION }] });
          continue;
        }
        return {
          reply: stripCardSentences(reply) || fallback,
          cards: [],
          itineraries: dedupeItineraries(shownItineraries, MAX_ITINERARY_CARDS),
          requests,
        };
      }

      return {
        reply,
        cards: dedupeCards(shownCards, config.ai.maxSearchResults),
        itineraries: dedupeItineraries(shownItineraries, MAX_ITINERARY_CARDS),
        requests,
      };
    }

    // Echo the model turn exactly as it came (it can carry thought signatures).
    contents.push({ role: 'model', parts });

    // Run the model's tool calls in parallel instead of one after another.
    const results = await Promise.all(
      calls.map((call) => runTool(call.name, call.args ?? {}, state)),
    );
    const responses = results.map(({ payload, cards: found, itineraries: plans = [] }, i) => {
      if (found.length) shownCards.push(...found);
      if (plans.length) shownItineraries.push(...plans);
      return { functionResponse: { name: calls[i].name, response: payload } };
    });
    contents.push({ role: 'user', parts: responses });
  }

  // Ran out of tool rounds: answer with whatever text we have.
  return {
    reply: lastText || fallback,
    cards: dedupeCards(shownCards, config.ai.maxSearchResults),
    itineraries: dedupeItineraries(shownItineraries, MAX_ITINERARY_CARDS),
    requests,
  };
}
