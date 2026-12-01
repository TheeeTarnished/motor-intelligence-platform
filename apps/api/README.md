# Motor Intelligence API

NestJS REST API, mounted under `/api/v1`, backed by the root shared Prisma schema (`../../prisma/schema.prisma`). This package is independently installable and keeps its own dependency manifest. Do not add database credentials or secrets to source control.

See [`docs/API.md`](docs/API.md) for the integration request/response contract, routes, required environment, and known TODOs. Start from `.env.example`, provide required values securely, then run:

```sh
npm install
npm run prisma:generate
npm run build
npm test
npm run start:dev
```

The import CLI requires operator-curated, versioned references and intentionally has no example rules. The LLM adapter is deliberately unconfigured pending provider selection; this service persists submitted diagnostic answers and returns a structured 503 instead of inventing analysis.
