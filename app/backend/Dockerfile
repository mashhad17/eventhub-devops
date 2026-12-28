# Multi-stage build: "test" runs the unit tests, "runtime" is the image that gets deployed.
FROM node:22-alpine AS base
WORKDIR /app
COPY package.json package-lock.json ./

FROM base AS test
RUN npm ci --no-audit --no-fund
COPY . .
RUN npm test

FROM base AS runtime
# Installs security fixes that are newer than the base image (found by Trivy).
RUN apk upgrade --no-cache
# npm is only needed to install the packages; removing it removes its vulnerabilities too.
RUN npm ci --omit=dev --no-audit --no-fund \
 && rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx
COPY app.js server.js validation.js ./
ARG APP_VERSION=dev
ENV APP_VERSION=$APP_VERSION
EXPOSE 3000
USER node
CMD ["node", "server.js"]
