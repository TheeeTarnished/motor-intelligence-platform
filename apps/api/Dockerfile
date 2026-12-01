FROM node:22-alpine
# Prisma detects the OpenSSL version at generate time to pick the matching
# query engine; without it the engine is built for openssl-1.1.x and fails to
# load on Alpine (OpenSSL 3).
RUN apk add --no-cache openssl
WORKDIR /workspace
COPY package.json package-lock.json ./
COPY apps/api/package.json apps/api/package.json
COPY apps/web-auth/package.json apps/web-auth/package.json
RUN npm install --include=dev
COPY . .
# Prisma Client generation needs a syntactically valid URL at image build time;
# docker-compose replaces this placeholder with the local database URL at runtime.
ENV DATABASE_URL=postgresql://build:build@127.0.0.1:5432/build?schema=public
RUN npm run prisma:generate
RUN npm run build:api
WORKDIR /workspace/apps/api
EXPOSE 3001
CMD ["npm", "run", "start:prod"]
