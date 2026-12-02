# Build the v-sekai.org static export — NO Node/Deno at runtime, NO Caddy (served by the BEAM edge / CDN).
# The generated openapi.json still comes from the uro image (override with --build-arg uro_image=...).
ARG uro_image=uro
FROM $uro_image AS openapi

FROM node:22-alpine AS base
RUN apk add --no-cache curl libc6-compat
RUN npm i -g corepack
ENV NEXT_TELEMETRY_DISABLED=1
WORKDIR /app

FROM base AS dependencies
COPY package.json yarn.lock* package-lock.json* pnpm-lock.yaml* ./
RUN \
	if [ -f pnpm-lock.yaml ]; then corepack enable pnpm && pnpm i --config.strict-dep-builds=false; \
	elif [ -f yarn.lock ]; then yarn --frozen-lockfile; \
	elif [ -f package-lock.json ]; then npm ci; \
	else echo "Lockfile not found." && exit 1; \
	fi

FROM base AS builder
WORKDIR /app
COPY --from=dependencies /app/node_modules ./node_modules
COPY . .
COPY --from=openapi /app/frontend/src/__generated/openapi.json ./src/__generated/openapi.json
# To build without the uro image, drop the two 'openapi'/'--from=openapi' lines and provide a committed
# src/__generated/openapi.json instead.

ENV NODE_ENV=production
# `npm run build` = openapi-ts && next build. With output:'export' this emits ./out (static HTML/JS).
RUN NEXT_PUBLIC_ORIGIN=http://testorigin NEXT_PUBLIC_API_ORIGIN=http://testorigin NEXT_PUBLIC_TURNSTILE_SITEKEY=0 npm run build

# Carry the static export as an artifact — NO Node/Deno and NO Caddy (per the edge-transport decision:
# the web edge is Elixir HTTP/3 in pure BEAM). The BEAM edge serves /site via Plug.Static (copy it into
# the app's static dir), or a CDN/object store (Tigris/R2) does. This image runs no server.
FROM busybox:1.37.0-musl AS runner
COPY --from=builder /app/out /site
