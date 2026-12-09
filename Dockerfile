FROM node:22-bookworm-slim

WORKDIR /app
ENV NODE_ENV=production

COPY package.json package-lock.json ./
RUN npm ci --omit=dev
COPY src/ ./src/
COPY drizzle/ ./drizzle/

USER node
EXPOSE 3000
CMD ["node", "src/index.js"]
