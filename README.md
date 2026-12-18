# Where Was I

Track the minute you're at in long YouTube videos. A dashboard to organize them, and a Chrome extension that saves your progress automatically and resumes where you left off.

## Setup

### 1. Google Cloud (one project for both)

- **YouTube Data API v3 key:** APIs & Services → enable "YouTube Data API v3" → Credentials → Create API key.
- **OAuth client ID:** Google Auth Platform → configure the consent screen (External, add yourself as a test user) → Clients → Create client → "Web application", with authorized JavaScript origins `http://localhost` and `http://localhost:5173`.

### 2. API

```sh
cd api
cp .env.example .env   # DATABASE_URL (Neon), YOUTUBE_API_KEY, GOOGLE_CLIENT_ID, JWT_SECRET
go run ./cmd/server    # migrates the schema and listens on :8080
```

### 3. Dashboard

```sh
cd dashboard
cp .env.example .env.local   # VITE_GOOGLE_CLIENT_ID (same client ID)
pnpm install
pnpm dev                     # http://localhost:5173 (proxies /api to :8080)
```

### 4. Extension

```sh
cd extension
pnpm install
pnpm build
```

In Chrome, open `chrome://extensions`, enable Developer mode, click "Load unpacked" and pick `extension/.output/chrome-mv3`. Sign in on the dashboard once; the extension reuses that session.

## Make commands

After the `.env` files are in place, the Makefile at the root runs everything (`make` comes preinstalled on macOS with the Xcode Command Line Tools):

```sh
make             # list the available commands
make dev         # start the API and dashboard together
make api         # start the API on :8080
make dashboard   # install deps and start the dashboard on :5173
make extension   # build and zip the extension into extension/.output/
make dev-bg      # start the dev servers in the background
make prod        # build and run the compiled server (API and dashboard on the API port)
make autostart   # keep the compiled server running at login and after crashes (macOS)
```

See [docs/autostart-plan.md](docs/autostart-plan.md) for the setup that `prod` and `autostart` need.

## Auth

Google sign-in only. The API sets two HttpOnly cookies: a 15-minute access token and a refresh token that rotates on every use and expires after 60 days **without activity**, so regular use never requires signing in again.

## Tests

```sh
cd api && go test ./...
cd dashboard && pnpm test
```
