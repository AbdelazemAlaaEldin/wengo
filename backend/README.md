# Wengo AI Assistant: backend (v1)

The first working version of the AI Assistant backend for Wengo: one Express
service that takes a chat message from the Flutter app, asks Gemini for an
answer, lets the model search the `OutingPost` collection through function
calling, returns the matching outings as cards, counts the 30-messages-a-day
limit, and stores the conversation.

Stack: Node.js + Express, MongoDB (`Wengo` database), Gemini `gemini-3.5-flash-lite`
on the free tier. Collection and field names follow the Data Plan v3 and the
Data Dictionary exactly.

---

## 1. Run it in two minutes (no key, no database)

```bash
cd wengo-ai-backend
npm install
npm run demo
```

That runs the whole pipeline in **dry mode**: no Gemini call, no MongoDB. It
prints the exact JSON request it would send to Gemini, the tool call the model
makes, the outings the search returns, the answer, the cards, and what got
stored. The 40 outings come from the project's own test data
(`src/data/sample/outings.json`), so the cards are real.

```bash
npm test        # 4 tests: cards, daily limit, chat storage, auth
npm start       # the server on http://localhost:3000
```

## 2. Get a free Gemini API key

1. Open the Gemini API key page: <https://ai.google.dev/gemini-api/docs/api-key>
   → **Create or view a Gemini API key**. It opens Google AI Studio.
2. Sign in with a Google account and accept the terms. AI Studio creates a
   default Google Cloud project and a key for it; if you already have projects,
   import the one you want under **Dashboard → Projects**.
3. Copy the key. Put it in `.env`:

   ```bash
   cp .env.example .env
   # then edit .env: GEMINI_API_KEY=your-key-here
   ```

4. `npm run demo` again. This time the answer comes from the model.

Notes that save time later:

- The free tier needs no billing account, but it is rate-limited per project
  (requests per minute and per day, resetting at midnight Pacific time). The
  current numbers are on <https://ai.google.dev/gemini-api/docs/rate-limits>.
- `gemini-3.5-flash-lite` is listed as free of charge on the free tier, input
  and output, on Google's pricing page:
  <https://ai.google.dev/gemini-api/docs/pricing>. So the model the team picked
  costs nothing to run for this project.
  If a request comes back with a quota error, the backend returns HTTP 502 with
  `error: "model_error"` and the reason.
- Some projects need verification before they can use the free tier. If AI
  Studio says so, verify the project there.
- The key stays on the server. It never goes into the Flutter app.
- The model is `gemini-3.5-flash-lite`, the one chosen for the project. Change
  it with `GEMINI_MODEL` in `.env` if you want to try another one.

## 3. Connect MongoDB Atlas

1. Create a cluster and a database called `Wengo` (Data Plan section 1).
2. Put the connection string in `.env` as `MONGODB_URI`. When it is set, the
   service uses MongoDB automatically; otherwise it uses the sample data.
3. Load the data. Either import the test workbook sheets (one sheet per
   collection, same names) or:

   ```bash
   MONGODB_URI="mongodb+srv://..." npm run seed:sample
   ```

   The script loads the 2 cities and the 40 outings with the same ids as the
   workbook, writes `AppSettings.aiDailyMessageLimit = 30`, and creates the two
   indexes the AI Assistant needs:

   | Collection | Index | Why |
   | --- | --- | --- |
   | `AIUsage` | `{ userId: 1, day: 1 }` unique | one counter per user per day |
   | `AIChat` | `{ lastUsedAt: 1 }` TTL, 15 days | chats delete themselves |

   The rest of the indexes in Data Plan section 5 are for the other endpoints.

## 4. The API

### `POST /api/ai/chat`

```bash
curl -s http://localhost:3000/api/ai/chat \
  -H 'content-type: application/json' \
  -H 'x-user-id: 010000000000000000000001' \
  -d '{"message":"فين أروح إسكندرية بأقل من ٢٠٠ جنيه؟"}'
```

```json
{
  "chatId": "6739...",
  "reply": "قلعة قايتباي أحلى حاجة بعد العصر...",
  "cards": [
    {
      "postId": "060000000000000000000001",
      "title": "Sunset at Qaitbay Citadel",
      "placeName": "Qaitbay Citadel",
      "city": "Alexandria",
      "costPerPerson": 170,
      "totalCost": 680,
      "numberOfPeople": 4,
      "vibes": ["Historic", "Beach"],
      "visitorsAverageRating": 5,
      "ratingsCount": 4,
      "authorRating": 5,
      "isKidFriendly": true,
      "coverPhotoUrl": "https://res.cloudinary.com/...",
      "datePosted": "2026-10-05T09:00:00.000Z"
    }
  ],
  "usage": { "used": 1, "limit": 30, "remaining": 29 },
  "model": "gemini-3.5-flash-lite",
  "dryRun": false
}
```

- `chatId` is optional in the request. Send it to continue a conversation;
  leave it out to start a new one.
- `cards` are the outings the search returned for this message, best first,
  deduplicated, at most 10. The app renders them; the model's text does not
  have to describe them.
- Errors: `400` empty or too long message, `401` missing/unknown `x-user-id`,
  `404` chat not found for this user, `429` daily limit reached, `502` Gemini
  failed (message says why).

### `GET /api/ai/chats/:chatId`

Returns the stored conversation: `{ chatId, startedAt, lastUsedAt, messages }`,
where each message is `{ messageId, sender, text, createdAt }` and `sender` is
`USER` or `AI`.

### `GET /health`

`{ ok, dataSource, model, dryRun }`.

### Who is the user

The app's own auth signs the user in. This service trusts the `x-user-id`
header (the `User.userId`, 24 hex characters) and checks the user exists in
MongoDB. Replace `src/auth.js` with the team's JWT middleware when the auth
endpoints are ready; nothing else has to change.

## 5. How a message flows

```
POST /api/ai/chat
  → auth (x-user-id)
  → load the chat's last 20 messages (AIChat)
  → AIUsage: +1 for today, refuse with 429 if it was already at the limit
  → Gemini generateContent
        system prompt + chat history + tools[searchOutings]
      ← model asks for searchOutings{city, budget, vibes, keyword, ...}
  → the tool queries OutingPost, Photo (cover), City
      → back to Gemini as a functionResponse
      ← model writes the answer
  → AIChat: append the user message and the answer, update lastUsedAt
  → 200 { reply, cards, usage }
```

**The tool.** One tool, `searchOutings`, declared in `src/ai/tools.js`. Its
arguments map one-to-one to real fields: `city` → `City.name` → `cityId`,
`keyword` → `placeName`/`title`/`description`/`review`, `vibes` → `vibes`,
`maxCostPerPerson` → `costPerPerson`, `maxTotalCost` → `totalCost`,
`kidFriendly` → `isKidFriendly`, `minRating` → `visitorsAverageRating`. Results
are ordered the way Data Plan section 4 says: a place-name match first, then
visitors' rating, then number of ratings, then newest. The model can call it
more than once per message (3 rounds max).

**The limit.** `AIUsage` gets one document per user per day
(`userId + day`, unique) and the limit is read from
`AppSettings.aiDailyMessageLimit`; if that document is missing, the backend
uses 30 and logs nothing. The counter is increased *before* the model call and
given back if the call fails, so a failed answer does not cost a message. The
day is the calendar day in `AI_DAY_TIMEZONE` (default `Africa/Cairo`), stored
as midnight UTC of that date.

**The chat.** One `AIChat` document per chat, messages embedded
(`{ messageId, sender, text, createdAt }`), `lastUsedAt` updated on every
message, and the 15-day TTL index removes the chat and its messages.

**The system prompt.** `prompts/system-prompt.md`, plain text, edit it without
touching code. It tells the model to answer in the user's language (Egyptian
Arabic or English), to call the tool for anything about outings, never to
invent a place or a price, and to keep replies short because the cards carry
the details. A small runtime block is appended: today's date and, on MongoDB,
the user's city.

## 6. What is in this version, and what is not

In: the chat endpoint, Gemini function calling, the outings search, cards, the
30/day limit, chat storage, dry mode, tests, sample data, seeding, the system
prompt file.

Not yet (next steps, in the order I would do them):

1. **Images.** The SRS says the assistant accepts photos. That needs a
   multipart endpoint, passing the image inline to Gemini, and deleting it
   after the answer (Data Plan section 6).
2. **Itineraries.** The tool searches `OutingPost` only. `Itinerary` +
   `ItineraryStep` would be a second tool, plus the user's likes and saves
   (Data Plan section 8 mentions them as context).
3. **Streaming.** `generateContent` returns the whole answer at once. If the
   chat feels slow on a phone, switch to `streamGenerateContent` and send the
   answer as it arrives.
4. **The 30 test questions** from Data Plan section 8 as a JSON file and a
   small runner that scores the answers by type.
5. **The real auth middleware** instead of the `x-user-id` header.

## 7. Notes for the team

- **Ids.** The dictionary says every PK is an ObjectId, but the workbook stores
  them as 24-hex strings. The repository matches a document by `_id` *or* by
  the named field (`postId`, `userId`, ...), so a sheet imported straight into
  Atlas and a seed script both work. Do not mix the two in one collection.
- **`vibes`.** Stored as an array in MongoDB (`["Historic","Beach"]`). The
  workbook writes them as `Historic|Beach`; the seed script splits them.
- **Costs** are whole EGP. `costPerPerson` is the field used for per-person
  budgets.
- **The dry-mode answer text** is composed locally from the tool result (see
  `src/ai/dryModel.js`), because no model is called. The search, the cards,
  the limit and the storage are real.
- **CORS** is not enabled: the only client is the Flutter app. Add
  `cors` if a web dashboard ever calls this.
- **Secrets**: `GEMINI_API_KEY` and `MONGODB_URI` live in `.env`, which is
  git-ignored. Never put either in the app or in the repository.
- **What was tested**: the dry-mode tests (`npm test`) cover the answer, the
  cards, the daily limit, the stored chat and the auth check. The MongoDB path
  was run end to end against a real MongoDB 7 instance with the sample data:
  search and ranking, cards with cover photos, both id shapes, the counter
  document, the 429, and the chat with its history. The one thing not run here
  is a live Gemini call, because that needs the team's key.

## 8. Layout

```
wengo-ai-backend/
  prompts/system-prompt.md        the model's instructions (edit freely)
  src/
    server.js                     starts the HTTP server
    app.js                        express app, routes, error mapping
    config.js                     environment -> config
    auth.js                       x-user-id -> req.userId (replace with JWT)
    ai/
      agent.js                    one assistant turn: model + tool loop
      geminiClient.js             the generateContent call, timeouts, retries
      tools.js                    searchOutings: declaration + runner
      dryModel.js                 the recorded turn used in dry mode
    data/
      index.js                    picks mongo or memory
      mongoRepository.js          MongoDB (Wengo)
      memoryRepository.js         the 40 sample outings, no database
      cards.js                    OutingPost -> card
      cities.js                   Alexandria / Beni Suef, Arabic + English names
      sample/outings.json         the test data, 40 outings
    services/
      limit.js                    the daily counter and its day
      chats.js                    AIChat messages
    routes/chat.js                POST /api/ai/chat, GET /api/ai/chats/:id
  scripts/demo.js                 the demo question, end to end
  scripts/seed-sample.js          load the sample data into Atlas
  test/chat.test.js               node --test
```
