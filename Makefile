# Ports come from each project's .env (PORT=...), with the usual defaults.
API_PORT := $(or $(shell sed -n "s/^PORT=['\"]*\([0-9]*\).*/\1/p" api/.env 2>/dev/null),8080)
DASHBOARD_PORT := $(or $(shell sed -n "s/^PORT=['\"]*\([0-9]*\).*/\1/p" dashboard/.env 2>/dev/null),5173)

# launchd agent that runs the compiled server at login and restarts it if it dies.
AGENT_LABEL := com.yt-videos-tracker
AGENT_PLIST := $(HOME)/Library/LaunchAgents/$(AGENT_LABEL).plist
AGENT_LOG := $(HOME)/Library/Logs/yt-videos-tracker.log
AGENT_TARGET = gui/$$(id -u)/$(AGENT_LABEL)

help:
	@echo "Usage: make <target>"
	@echo ""
	@echo "  dev        Start the API and dashboard together"
	@echo "  api        Start the API on :$(API_PORT)"
	@echo "  dashboard  Install deps and start the dashboard on :$(DASHBOARD_PORT)"
	@echo "  extension  Build and zip the extension into extension/.output/"
	@echo "  dev-bg     Start the API and dashboard dev servers in the background (logs in /tmp/yt-*.log)"
	@echo "  status     Show what is listening on :$(API_PORT) and :$(DASHBOARD_PORT), and the autostart agent"
	@echo "  stop       Stop whatever is listening on :$(API_PORT) and :$(DASHBOARD_PORT)"
	@echo ""
	@echo "  build          Compile the API into api/bin/server and the dashboard into dashboard/dist"
	@echo "  prod           Build and run the compiled server: API and dashboard on :$(API_PORT)"
	@echo "  autostart      Build and keep it running in the background, at login and after a crash"
	@echo "                 (rerun to deploy changes; logs in $(AGENT_LOG))"
	@echo "  autostart-off  Stop it and remove it from login"

dev:
	$(MAKE) -j2 api dashboard

api:
	cd ./api && go run ./cmd/server
dashboard: dashboard/node_modules
	cd ./dashboard && pnpm dev
extension: extension/node_modules
	cd ./extension && pnpm zip && open .output/

# Reinstall only when the manifest or lockfile is newer than node_modules.
dashboard/node_modules: dashboard/package.json dashboard/pnpm-lock.yaml
	cd ./dashboard && pnpm install
	@touch $@
extension/node_modules: extension/package.json extension/pnpm-lock.yaml
	cd ./extension && pnpm install
	@touch $@

dev-bg: dashboard/node_modules
	cd ./api && nohup go run ./cmd/server > /tmp/yt-api.log 2>&1 &
	cd ./dashboard && nohup pnpm dev > /tmp/yt-dashboard.log 2>&1 &
	@echo "Started. Logs: tail -f /tmp/yt-api.log /tmp/yt-dashboard.log"
status:
	@out=$$(lsof -nP -iTCP:$(API_PORT) -iTCP:$(DASHBOARD_PORT) -sTCP:LISTEN); \
	if [ -n "$$out" ]; then echo "$$out"; else echo "Nothing running"; fi
	@launchctl list | grep -F $(AGENT_LABEL) || echo "Autostart agent not installed"
stop:
	@pids=$$(lsof -nP -iTCP:$(API_PORT) -iTCP:$(DASHBOARD_PORT) -sTCP:LISTEN -t | xargs); \
	if [ -n "$$pids" ]; then kill $$pids && echo "Stopped $$pids"; else echo "Nothing running"; fi

build: dashboard/node_modules
	cd ./api && go build -o bin/server ./cmd/server
	cd ./dashboard && pnpm build

prod: build
	cd ./api && DASHBOARD_DIR=$(CURDIR)/dashboard/dist ./bin/server

# WorkingDirectory makes the server load api/.env.
define AGENT_PLIST_XML
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$(AGENT_LABEL)</string>
  <key>WorkingDirectory</key><string>$(CURDIR)/api</string>
  <key>ProgramArguments</key><array><string>$(CURDIR)/api/bin/server</string></array>
  <key>EnvironmentVariables</key><dict>
    <key>DASHBOARD_DIR</key><string>$(CURDIR)/dashboard/dist</string>
    <key>GIN_MODE</key><string>release</string>
  </dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$(AGENT_LOG)</string>
  <key>StandardErrorPath</key><string>$(AGENT_LOG)</string>
</dict></plist>
endef
export AGENT_PLIST_XML

# If the agent is already loaded it is restarted, so rerunning deploys the new build.
autostart: build
	@mkdir -p $(dir $(AGENT_PLIST)) $(dir $(AGENT_LOG))
	@printf '%s\n' "$$AGENT_PLIST_XML" > $(AGENT_PLIST)
	@if launchctl print $(AGENT_TARGET) >/dev/null 2>&1; then \
		launchctl kickstart -k $(AGENT_TARGET); \
	else \
		launchctl bootstrap gui/$$(id -u) $(AGENT_PLIST); \
	fi
	@echo "Running on http://localhost:$(API_PORT). Logs: tail -f $(AGENT_LOG)"
autostart-off:
	-@launchctl bootout $(AGENT_TARGET) 2>/dev/null
	@rm -f $(AGENT_PLIST)
	@echo "Autostart agent removed"

.PHONY: help dev api dashboard extension dev-bg status stop build prod autostart autostart-off
