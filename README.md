# Agri Sell

Flutter web and mobile marketplace application.

## Building & Deploying Web (Portable Across Servers)

### 1. Build static bundle (`build/web`)

PowerShell:
```powershell
.\scripts\build_web.ps1 -ApiBaseUrl "https://api.example.com/api/v1"
```

Bash:
```bash
./scripts/build_web.sh "https://api.example.com/api/v1"
```

If `-ApiBaseUrl` / `$1` is omitted:
- On non-localhost web deployments, the app automatically uses `<origin>/api/v1` (same-origin).
- You can edit `build/web/config.js` (`window.APP_CONFIG.apiBaseUrl`) directly on any server without rebuilding.

### 2. Deploy on Render

#### Recommended (Same-Origin for `SameSite=Lax` HttpOnly Cookies)
* **Option A — Go serves Flutter Web (`SERVE_WEB_DIR`):** Copy `build/web` into the Go container/service (e.g. `/app/public`) and set `SERVE_WEB_DIR=/app/public`. Both UI and `/api/v1/*` run on one Render Web Service and one origin.
* **Option B — Docker Nginx Proxy (`deploy/render.yaml`):** Deploy [deploy/Dockerfile](deploy/Dockerfile) with `API_UPSTREAM=https://agrisell-api.onrender.com` (leaving `API_BASE_URL` empty so the app calls `<origin>/api/v1`). Nginx proxies `/api/` to Go on the same origin.

#### Separate Static Site + Go API
If deploying `build/web` on a separate origin (e.g. Render Static Site or Firebase Hosting):
1. Set `API_BASE_URL=https://<your-go-service>/api/v1` in `config.js` or at build time.
2. On the Go service, set `CORS_ALLOWED_ORIGINS=https://<your-web-origin>`, `TRUST_PROXY=true`, and `COOKIE_SAMESITE=none` (with `APP_ENV=production` and `ENV=production`).

### 3. Deploy to Firebase Hosting
```bash
firebase deploy --only hosting
```
[firebase.json](firebase.json) includes SPA rewrites, security headers, and `Cache-Control` rules.

### 4. Deploy with Docker / Nginx on Any Server
```bash
docker build -f deploy/Dockerfile -t agri-sell-web .
docker run -d -p 8080:80 \
  -e API_UPSTREAM="http://your-go-backend:8080" \
  agri-sell-web
```
Or serve `build/web` directly with [deploy/nginx.conf](deploy/nginx.conf).
