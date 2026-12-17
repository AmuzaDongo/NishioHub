# Stage 1: Build React
FROM node:22-alpine AS builder

WORKDIR /app

ARG NODE_MAX_OLD_SPACE_SIZE=4096
ARG VITE_API_BASE_URL=https://api.nishiohub.com/api/v1

ENV NODE_OPTIONS="--max-old-space-size=${NODE_MAX_OLD_SPACE_SIZE}" \
    VITE_API_BASE_URL=${VITE_API_BASE_URL} \
    NPM_CONFIG_AUDIT=false \
    NPM_CONFIG_FUND=false

COPY package.json package-lock.json ./
COPY patches ./patches

RUN npm ci --no-audit --no-fund

# Copy application sources after installing dependencies to preserve layer caching.
# .dockerignore excludes local dependencies, build output, and environment files.
COPY . .

RUN npm run build


# Stage 2: Serve React with Nginx
FROM nginx:stable-alpine

# Remove default Nginx content
RUN rm -rf /usr/share/nginx/html/*

# Copy production build
COPY --from=builder /app/dist /usr/share/nginx/html

# Copy Nginx configuration
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
