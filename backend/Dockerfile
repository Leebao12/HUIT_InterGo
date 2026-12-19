# Build from repository root: docker build -f backend/Dockerfile .
FROM node:24.20.0-bookworm-slim AS build
WORKDIR /app/backend
COPY backend/package*.json ./
RUN npm ci
COPY backend/ ./
RUN npm run build

# Administrative tools have their own image and DDL credentials/job identity.
FROM build AS admin
ENTRYPOINT ["npm", "run"]
CMD ["db:migrate:deploy"]

FROM build AS production-deps
RUN npm prune --omit=dev

FROM node:24.20.0-bookworm-slim AS runtime
ENV NODE_ENV=production PORT=10000 NODE_OPTIONS="--max-old-space-size=144"
WORKDIR /app/backend
COPY --from=production-deps --chown=node:node /app/backend/node_modules ./node_modules
COPY --from=build --chown=node:node /app/backend/dist ./dist
COPY --from=build --chown=node:node /app/backend/assets ./assets
COPY --from=build --chown=node:node /app/backend/package.json ./package.json
USER node
EXPOSE 10000
CMD ["node", "dist/server.js"]
