import assert from 'node:assert/strict';
import test from 'node:test';

import { createApp } from '../src/app.js';

const USER_ID = '010000000000000000000001'; // a real User.userId from the test data
const QUESTION = 'فين أروح إسكندرية بأقل من ٢٠٠ جنيه؟';

async function startApp(config = {}) {
  const created = await createApp({
    config: { dryRun: true, dataSource: 'memory', ...config },
  });
  const server = created.app.listen(0);
  await new Promise((resolve) => server.once('listening', resolve));

  return {
    ...created,
    base: `http://127.0.0.1:${server.address().port}`,
    async close() {
      server.close();
      await created.repo.close?.();
    },
  };
}

function ask(app, message, { chatId } = {}) {
  return fetch(`${app.base}/api/ai/chat`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-user-id': USER_ID },
    body: JSON.stringify(chatId ? { message, chatId } : { message }),
  });
}

test('answers an Arabic budget question with real cards from the outings data', async (t) => {
  const app = await startApp();
  t.after(() => app.close());

  const response = await ask(app, QUESTION);
  assert.equal(response.status, 200);
  const body = await response.json();

  assert.equal(typeof body.reply, 'string');
  assert.ok(body.reply.length > 10, 'the reply should not be empty');

  assert.ok(body.cards.length > 0, 'the question should return cards');
  for (const card of body.cards) {
    assert.equal(card.city, 'Alexandria');
    assert.ok(card.costPerPerson < 200, `${card.placeName} is ${card.costPerPerson} per person`);
    assert.equal(typeof card.postId, 'string');
    assert.ok(Array.isArray(card.vibes));
  }

  assert.deepEqual(body.usage, { used: 1, limit: 30, remaining: 29 });

  // The request that would go to Gemini: system prompt, tool declaration, and
  // the user's message.
  const request = body.debug.requests[0];
  assert.match(request.systemInstruction.parts[0].text, /Wengo/);
  assert.equal(request.tools[0].functionDeclarations[0].name, 'searchOutings');
  assert.equal(request.contents.at(-1).parts[0].text, QUESTION);

  // The second call carries the tool result back to the model.
  const second = body.debug.requests[1];
  const toolResult = second.contents.at(-1).parts[0].functionResponse;
  assert.equal(toolResult.name, 'searchOutings');
  assert.ok(toolResult.response.count > 0);
});

test('refuses the message after the daily limit and does not store it', async (t) => {
  const app = await startApp({ ai: { defaultDailyLimit: 1 } });
  t.after(() => app.close());

  const first = await ask(app, QUESTION);
  assert.equal(first.status, 200);

  const second = await ask(app, QUESTION);
  assert.equal(second.status, 429);
  const body = await second.json();
  assert.equal(body.error, 'daily_limit_reached');
  assert.equal(body.usage.used, 1);
});

test('stores the conversation and returns it from the chat endpoint', async (t) => {
  const app = await startApp();
  t.after(() => app.close());

  const response = await ask(app, QUESTION);
  const body = await response.json();

  const stored = await (await fetch(`${app.base}/api/ai/chats/${body.chatId}`, {
    headers: { 'x-user-id': USER_ID },
  })).json();

  assert.equal(stored.messages.length, 2);
  assert.deepEqual(stored.messages.map((m) => m.sender), ['USER', 'AI']);
  assert.equal(stored.messages[0].text, QUESTION);
  assert.match(stored.messages[0].messageId, /^[0-9a-f]{24}$/);
});

test('rejects a request without a user id', async (t) => {
  const app = await startApp();
  t.after(() => app.close());

  const response = await fetch(`${app.base}/api/ai/chat`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ message: QUESTION }),
  });

  assert.equal(response.status, 401);
  assert.equal((await response.json()).error, 'missing_user_id');
});
