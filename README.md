# Wengo

**An AI assistant for planning day trips in Egypt.** It suggests real places, works out what the day costs, and answers with ready-made cards.

[اقرأ بالعربي](README.ar.md)

![Wengo architecture](docs/architecture.svg)

> **Note:** the Flutter app source is not in this repository yet. What is here is the backend, the place data and the design. The app code will be added later.

---

## What it does

You ask in Arabic or English: "I want to go out with friends on Friday, budget 300 EGP each, in Cairo." The assistant reads the request, searches the place data, and answers with suggestions: name, description, cost per person, and governorate.

- **150 real places** across 4 governorates: Cairo, Giza, Alexandria, Beni Suef.
- **Bilingual**: every place has an Arabic and an English name and description, and the assistant replies in the language it was asked in.
- **Cost is computed, not guessed**: cost per person = the place's cost items (tickets + food + transport + other) divided by the group size.
- **Day plans too**: 20 itineraries, each a whole day with its stops in order, their times and their cost. "Spend a day in Alexandria" gets a plan, not a single place.
- **Daily limit**: 30 messages per user per day.

## Stack

| Part | Technology |
| --- | --- |
| App | Flutter (Android / iOS / Web) |
| Backend | Node.js + Express |
| AI | Gemini with function calling |
| Data | MongoDB Atlas (database `Wengo`) |

## Running it

Node 20.6 or newer.

```bash
cd backend
npm install
npm start
```

That runs on `http://localhost:3000` with no setup at all: it uses 40 sample places from `src/data/sample` and stays in **dry mode** (no Gemini call, it prints the request it would have sent). To turn the model on:

```bash
cp .env.example .env
# set GEMINI_API_KEY
```

To run against the full data in MongoDB:

```bash
# set MONGODB_URI in .env first
node scripts/seed-places.js --file ../data/places.json --commit
```

That one run also loads the 20 itineraries and their 50 steps, from `backend/src/data/sample/itineraries.json` (pass `--itineraries <path>` for another file).

## API

| Method | Path | What it does |
| --- | --- | --- |
| GET | `/health` | Server status, data source, model |
| POST | `/api/ai/chat` | A user message; returns the assistant reply and place cards |
| GET | `/api/ai/chats/:chatId` | Chat history |

Every `/api/ai` route needs an `x-user-id` header.

## Tests

```bash
npm test
```

## Notes

- Photos are blank in the data (the fields exist, no image files ship with it).
- Data rows carry a `(Test data)` marker in the description and the review, because this is seed data for a university project.

## Project layout

```
backend/            the full backend: Express + Gemini + repositories
data/places.json    4 cities, 150 places, 339 cost items, 414 photos
backend/src/data/sample/itineraries.json   20 day plans, 50 stops
docs/               architecture diagram
screenshots/        app screenshots (empty for now)
```
