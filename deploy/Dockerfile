# Multi-stage Dockerfile for deploying Agri Sell Web on any server or container platform
FROM ghcr.io/cirruslabs/flutter:stable AS build

ARG API_BASE_URL=""
ARG BASE_HREF="/"

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN flutter build web --release \
    --base-href="${BASE_HREF}" \
    ${API_BASE_URL:+--dart-define=API_BASE_URL=${API_BASE_URL}}

FROM nginx:alpine AS runtime
COPY --from=build /app/build/web /usr/share/nginx/html
COPY deploy/nginx.conf /etc/nginx/conf.d/default.conf
COPY deploy/docker-entrypoint.sh /docker-entrypoint.d/40-config-js.sh
RUN chmod +x /docker-entrypoint.d/40-config-js.sh

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
