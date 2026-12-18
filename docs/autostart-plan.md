# Autostart (local, macOS)

Status: **implemented**. Keeps the app running on this Mac while usage is personal.
Once the app is distributed (see [publishing-plan.md](publishing-plan.md)), this is no longer needed.

## How it works

- `make build` compiles the API into `api/bin/server` and the dashboard into `dashboard/dist`.
- With `DASHBOARD_DIR` set, the Go server also serves the built dashboard (SPA fallback to `index.html`; unknown `/api/*` paths still return JSON 404s). API and dashboard share one origin, the API port, so no dev server or Vite proxy is involved.
- `make autostart` builds, writes a launchd agent to `~/Library/LaunchAgents/com.yt-videos-tracker.plist` and loads it:
  - `RunAtLoad`: starts at login, so it survives reboots.
  - `KeepAlive`: restarts the server if it dies (e.g. if Neon is unreachable at boot, it retries until it connects).
  - `WorkingDirectory` is `api/`, so `api/.env` is loaded. Only the compiled binary runs, so the minimal launchd `PATH` is not a problem.

## Commands

```sh
make prod           # build and run the compiled server in the foreground
make autostart      # build and keep it running at login and after crashes; rerun to deploy changes
make autostart-off  # stop it and remove it from login
make status         # ports in use and the agent (PID, last exit status)
tail -f ~/Library/Logs/yt-videos-tracker.log
```

`make stop` kills whatever listens on the ports, but launchd restarts the agent right away. Use `make autostart-off` to stop it for good.

## Notes

- `make dev` / `make api` use the same API port as the agent: run `make autostart-off` before developing, and `make autostart` again afterwards.
- The dashboard is served on the API port (e.g. `http://localhost:8080`), not the dev server's port. That means:
  - Google Auth Platform → Clients: add `http://localhost:<API port>` to **Authorized JavaScript origins**.
  - Extension: set `WXT_DASHBOARD_URL` to the same URL in `extension/.env` and rebuild it, so the popup links open the right dashboard.
- `VITE_GOOGLE_CLIENT_ID` is baked into the dashboard at build time; rerun `make autostart` after changing it.

## Alternative

Docker Compose with `restart: unless-stopped` + Docker Desktop set to start at login. Heavier, but cross-platform.
