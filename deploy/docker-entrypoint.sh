#!/bin/sh
set -eu

# 1. Allows setting API_BASE_URL at container runtime without rebuilding the Flutter bundle.
if [ -n "${API_BASE_URL:-}" ]; then
  ESCAPED_URL=$(printf '%s' "$API_BASE_URL" | sed 's/\\/\\\\/g; s/"/\\"/g')
  cat <<EOF > /usr/share/nginx/html/config.js
// Runtime API configuration injected at container startup.
window.APP_CONFIG = {
  apiBaseUrl: "${ESCAPED_URL}",
};
EOF
fi

# 2. Optional same-origin reverse proxy for /api/ when API_UPSTREAM (e.g. http://go-api:8080) is set.
# Keeps cookies same-origin (SameSite=Lax) on any server or container platform.
if [ -n "${API_UPSTREAM:-}" ]; then
  UPSTREAM_CLEAN=$(printf '%s' "$API_UPSTREAM" | sed 's:/*$::')
  PROXY_BLOCK=$(cat <<EOF
location /api/ {
        proxy_pass ${UPSTREAM_CLEAN}/api/;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
EOF
)
  awk -v block="$PROXY_BLOCK" '{gsub("#API_PROXY_PLACEHOLDER#", block); print}' /etc/nginx/conf.d/default.conf > /tmp/default.conf.tmp
  mv /tmp/default.conf.tmp /etc/nginx/conf.d/default.conf
fi
