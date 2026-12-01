# Backend API integration contract

The API is NestJS/TypeScript and uses the shared Prisma schema at `../../prisma/schema.prisma`. It never embeds database credentials. The generated client is the root workspace dependency `@prisma/client`; run generation from the API directory with `npm run prisma:generate` after the shared schema is in place.

## Required environment

- `API_PORT` (optional, defaults to `3001`)
- `DATABASE_URL`
- `AUTH_ACCESS_TOKEN_SECRET` (at least 32 characters)
- `AUTH_REFRESH_TOKEN_SECRET` (at least 32 characters; use a different secret)
- Optional future AI settings: `LLM_PROVIDER`, `LLM_API_KEY`, `LLM_MODEL`, `LLM_TIMEOUT_MS`. No provider or model has been selected; the API intentionally returns `503` for non-safety AI analysis until one is configured.

## Wire format

Successes are `{ "success": true, "data": ... }` (session endpoints may add a `message`). Failures are `{ "success": false, "error": { "code": "...", "message": "..." }, "path": "...", "timestamp": "..." }`. Validation and ownership errors use standard HTTP statuses. Authenticated endpoints require `Authorization: Bearer <accessToken>`.

Routes are prefixed `/api/v1`.

## Authentication

- `POST /auth/register`: `{ name, email, password, phone? }`
- `POST /auth/login`: `{ email, password }`
- `POST /auth/refresh`: `{ refreshToken }` (also accepts a Bearer refresh token)
- `POST /auth/logout`: `{ refreshToken }` (revokes idempotently)

Register/login/refresh return `{ user, accessToken, refreshToken, tokenType: "Bearer", expiresIn: 900 }`. Access JWTs last 15 minutes. Refresh tokens are signed opaque-to-client credentials, persisted only as SHA-256 hashes, expire after 30 days, and rotate transactionally. Clients must replace the old refresh token when refreshing.

## Users and vehicles

- `GET/PATCH /users/me`
- `GET/POST /motorcycles`
- `GET/PATCH/DELETE /motorcycles/:id`
- `POST /motorcycles/:id/odometer`: `{ odometerValue, note? }`
- `GET/POST /motorcycles/:motorcycleId/maintenance-records`
- `GET/POST /motorcycles/:motorcycleId/inspections`
- `GET /motorcycles/:motorcycleId/schedules`
- `GET /components?category=&driveType=&coolingType=`
- `GET /notifications`; `PATCH /notifications/:id/read`

Maintenance/inspection create payloads carry `performedAt` / `inspectedAt` ISO timestamps, optional `odometerValue`, and `items: [{ componentId?, itemName, action/result, notes? }]` as applicable. Schedule rules are eligible only when `sourceReference` and `sourceVersion` are nonempty and the rule brand/model/year/variant profile matches. Missing rule profile dimensions are wildcards, but at least brand or model must be specified by imports. No schedule rule is seeded by this app.

## Diagnostic flow

- `POST /diagnostics/sessions`: `{ motorcycleId, componentId }`
- `GET /diagnostics/sessions/:id`
- `POST /diagnostics/sessions/:id/answers`: `{ questionId, answerValue?, answerText? }`
- `GET /diagnostics/sessions/:id/result`
- `GET /diagnostics/history`

The first question is in `data.nextQuestion`; all five applicable static base questions are persisted when a session starts and returned in session data. Chain questions require known chain drive, coolant questions require known liquid cooling. Answer records are persisted before any provider call. A deterministic safety rule may immediately create a `needs_review` result for severe brake failure, dangerous tire conditions, or overheating. Otherwise, when static questions are exhausted, no LLM provider yields HTTP `503` (`AI_PROVIDER_NOT_CONFIGURED`); the session and answers remain resumable. No fabricated diagnostic answer/result is returned.

## Maintenance-rule importer

`npm run import:rules -- <path-to-json>` imports validated sourced entries from the format in `src/importer/rules.example.json`. The example is intentionally empty. Import requires a real source reference, source version, a vehicle profile (brand and/or model), at least one interval, and a known shared Component code. It does not seed demonstration data. Import is append-only; operational de-duplication/revision policy is a TODO pending source governance.

## TODO / open decisions

- Select an LLM provider/model, implement its adapter, timeout/retry policy, and structured output validation integration; do not change the `AiProvider` interface or assume a vendor until selected.
- Finalize refresh token cookie/storage policy separately for web and mobile.
- Curate maintenance references and define version/replacement policy before importing rules.
- Specify maintenance schedule generation/materialization policy and notification creation/retention; this API only serves existing generated schedules/notifications.
