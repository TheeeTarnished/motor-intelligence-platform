FROM node:22-alpine
WORKDIR /workspace
COPY package.json package-lock.json ./
COPY apps/api/package.json apps/api/package.json
COPY apps/web-auth/package.json apps/web-auth/package.json
RUN npm ci
COPY . .
ENV API_BASE_URL=http://api:3001/api/v1
RUN npm run build:web
WORKDIR /workspace/apps/web-auth
EXPOSE 3000
CMD ["npm", "run", "start"]
