#!/usr/bin/env bash
set -euo pipefail

API_BASE_URL="${1:-}"
BASE_HREF="${2:-/}"

flutter pub get

BUILD_ARGS=(build web --release --base-href="${BASE_HREF}")
if [ -n "${API_BASE_URL}" ]; then
  BUILD_ARGS+=("--dart-define=API_BASE_URL=${API_BASE_URL}")
fi

flutter "${BUILD_ARGS[@]}"

if [ -n "${API_BASE_URL}" ]; then
  ESCAPED_URL=$(printf '%s' "$API_BASE_URL" | sed 's/\\/\\\\/g; s/"/\\"/g')
  cat <<EOF > build/web/config.js
// Runtime API configuration for Web deployments.
window.APP_CONFIG = {
  apiBaseUrl: "${ESCAPED_URL}",
};
EOF
fi

echo "Web build complete at build/web"
