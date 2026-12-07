# Wengo

An AI assistant that plans day trips in Egypt. You say what you want in Arabic or English, and it comes back with real places, what the day will cost, and ready-made cards you can act on.

## What it does

You ask something like "I want to go out with friends on Friday, 300 EGP each, in Cairo." The assistant reads the request, searches the place data, and answers with suggestions: name, description, cost per person, and governorate.

- **150 real places** across 4 governorates: Cairo, Giza, Alexandria, Beni Suef
- **Arabic and English**: every place has both, and the assistant answers in the language it was asked in
- **Cost is computed, not guessed**: cost per person = the place's cost items (tickets, food, transport, other) divided by the group size
- **Cards, not paragraphs**: the model picks the places itself and returns them as cards

## Built with

| Part | Technology |
| --- | --- |
| App | Flutter (Android, iOS, Web) |
| Backend | Node.js, Express |
| AI | Gemini with function calling |
| Data | MongoDB Atlas, database `Wengo` |

## Repository layout

```
app/          Flutter app
backend/      Express API, Gemini agent, repositories, place data and seed script
```

The backend has its own detailed README: [backend/README.md](backend/README.md) covers the API, the data model, the message flow and what is not built yet.

## Running it

Backend (Node 20.6 or newer):

```bash
cd backend
npm install
npm start
```

It runs on http://localhost:3000. Without a `.env` it falls back to in-memory sample data and dry mode, printing the request it would have sent instead of calling Gemini. To use MongoDB and the real model, copy `.env.example` to `.env` and set `MONGODB_URI` and `GEMINI_API_KEY`.

App:

```bash
cd app
flutter pub get
flutter run
```

## API

| Method | Path | What it does |
| --- | --- | --- |
| GET | `/health` | Server status, data source, model |
| POST | `/api/ai/chat` | A user message; returns the reply and place cards |
| GET | `/api/ai/chats/:chatId` | Chat history |

Every `/api/ai` route takes an `x-user-id` header.

## Tests

```bash
cd backend
npm test
```

## Notes

- Photos are blank in the data: the fields exist, no image files ship with it.
- The place data is seed data for a university graduation project.
