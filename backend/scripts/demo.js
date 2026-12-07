/**
 * The demo the team asked for: one Arabic question, the request that would go
 * to Gemini, the tool call, the answer, and the cards.
 *
 *   npm run demo
 *
 * Runs in dry mode against the 40 sample outings, so no API key and no
 * database are needed. Add GEMINI_API_KEY to .env to see a real answer.
 */

import { createApp } from '../src/app.js';

const USER_ID = '010000000000000000000001'; // a real User.userId from the test data
const QUESTION = 'فين أروح إسكندرية بأقل من ٢٠٠ جنيه؟';

function section(title) {
  console.log(`\n${'─'.repeat(78)}\n${title}\n${'─'.repeat(78)}`);
}

function pad(text, width) {
  const value = String(text ?? '');
  return value.length >= width ? `${value.slice(0, width - 1)}…` : value.padEnd(width);
}

const { app, config, repo, client } = await createApp({
  config: { dryRun: true, dataSource: 'memory', debug: true },
});

const server = app.listen(0);
await new Promise((resolve) => server.once('listening', resolve));
const base = `http://127.0.0.1:${server.address().port}`;

try {
  section('1. The question');
  console.log(QUESTION);

  const response = await fetch(`${base}/api/ai/chat`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-user-id': USER_ID },
    body: JSON.stringify({ message: QUESTION }),
  });
  const body = await response.json();

  if (!response.ok) {
    console.error(`HTTP ${response.status}`);
    console.error(JSON.stringify(body, null, 2));
    process.exitCode = 1;
  } else {
    const [firstRequest, secondRequest] = body.debug.requests;

    section('2. The exact request it sends to Gemini (first call)');
    console.log(JSON.stringify(firstRequest, null, 2));

    section('3. The tool call the model makes, and what the database returns');
    const modelTurn = (secondRequest?.contents ?? []).find((content) => content.parts?.some((part) => part.functionCall));
    const call = modelTurn?.parts.find((part) => part.functionCall)?.functionCall;
    console.log(`functionCall: ${call?.name}(${JSON.stringify(call?.args)})`);

    const toolTurn = secondRequest?.contents?.at(-1);
    const toolResult = toolTurn?.parts?.find((part) => part.functionResponse)?.functionResponse?.response;
    console.log(`tool returned: ${toolResult?.count} outing(s), filters ${JSON.stringify(toolResult?.filters)}`);

    section('4. The answer');
    console.log(body.reply);

    section('5. The cards the app renders');
    console.log(`${pad('placeName', 30)} ${pad('city', 12)} ${pad('EGP/person', 11)} ${pad('rating', 8)} vibes`);
    for (const card of body.cards) {
      console.log(`${pad(card.placeName, 30)} ${pad(card.city, 12)} ${pad(card.costPerPerson, 11)} ${pad(`${card.visitorsAverageRating}/5`, 8)} ${card.vibes.join(', ')}`);
    }

    section('6. What was stored and what it cost the user');
    const stored = await (await fetch(`${base}/api/ai/chats/${body.chatId}`, { headers: { 'x-user-id': USER_ID } })).json();
    console.log(`chatId: ${body.chatId}`);
    console.log(`messages stored: ${stored.messages.length} (${stored.messages.map((m) => m.sender).join(', ')})`);
    console.log(`daily usage: ${body.usage.used}/${body.usage.limit} (${body.usage.remaining} left today)`);
    console.log(`model: ${body.model}${body.dryRun ? '  (dry mode: no request left this machine)' : ''}`);

    if (body.dryRun) {
      section('Note');
      console.log('Dry mode replays a recorded model turn: the search, the database lookup, the cards,');
      console.log('the daily limit and the chat storage all ran for real. Put a GEMINI_API_KEY in .env');
      console.log('and run `npm run demo` again to get the real model answer.');
    }
  }
} finally {
  server.close();
  await repo.close?.();
}
