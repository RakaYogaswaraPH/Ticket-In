# =============================================================================
# Stage 1: Build SvelteKit Static SPA (Tailwind v4 + Svelte 5)
# =============================================================================
ARG NODE_VERSION=24-alpine
FROM node:${NODE_VERSION} AS builder

WORKDIR /app

COPY package.json package-lock.json .npmrc* ./
RUN npm ci

COPY . .
RUN npm run build

# =============================================================================
# Stage 2: Production Nginx Static Server + Zammad API/WS Reverse Proxy
# =============================================================================
FROM nginx:alpine

COPY --from=builder /app/build /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
