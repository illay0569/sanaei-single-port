#!/usr/bin/env bash
# Sanaei 3x-ui, single-port edition.
# Runs the official 3x-ui image untouched behind Caddy, so the panel,
# subscription server and WebSocket inbounds all share ONE public port.
# Designed for rootless Podman (no root needed) on a Linux server/shell
# that exposes a single HTTP port behind its own HTTPS front.
set -euo pipefail

BASE="${SANAEI_HOME:-$HOME/sanaei}"
PORT="${SANAEI_PORT:-8080}"          # the single public port
PANEL_PORT=2053                      # 3x-ui panel (internal only)
SUB_PORT=2096                        # 3x-ui subscription (internal only)
WS_PORTS=(10001 10002 10003)         # inbound ports (internal only)

command -v podman >/dev/null || { echo "podman is required"; exit 1; }

rand() { head -c 18 /dev/urandom | base64 | tr -dc 'a-zA-Z0-9' | head -c 16; }
PANEL_PATH="$(rand)"
SUB_PATH="$(rand)"
mkdir -p "$BASE/db" "$BASE/cert"

cat > "$BASE/Caddyfile" <<EOF
:$PORT {
	handle /$PANEL_PATH/* {
		reverse_proxy 127.0.0.1:$PANEL_PORT
	}
	handle /$SUB_PATH/* {
		reverse_proxy 127.0.0.1:$SUB_PORT
	}
	handle /ws1* {
		reverse_proxy 127.0.0.1:${WS_PORTS[0]}
	}
	handle /hu1* {
		reverse_proxy 127.0.0.1:${WS_PORTS[0]}
	}
	handle /ws2* {
		reverse_proxy 127.0.0.1:${WS_PORTS[1]}
	}
	handle /ws3* {
		reverse_proxy 127.0.0.1:${WS_PORTS[2]}
	}
	handle {
		respond "It works!"
	}
}
EOF

podman pod exists sanaei 2>/dev/null || podman pod create --name sanaei -p "127.0.0.1:$PORT:$PORT"
podman rm -f sanaei-3xui sanaei-caddy >/dev/null 2>&1 || true

podman run -d --pod sanaei --name sanaei-3xui --restart=unless-stopped \
	-e XRAY_VMESS_AEAD_FORCED=false \
	-v "$BASE/db:/etc/x-ui" -v "$BASE/cert:/root/cert" \
	ghcr.io/mhsanaei/3x-ui:latest

podman run -d --pod sanaei --name sanaei-caddy --restart=unless-stopped \
	-v "$BASE/Caddyfile:/etc/caddy/Caddyfile:ro" \
	docker.io/library/caddy:2-alpine

# Wait for the panel, then set its secret base path + subscription path
# through the panel's own CLI settings (no code changes to 3x-ui).
for i in $(seq 1 30); do
	podman exec sanaei-3xui /app/x-ui setting -show >/dev/null 2>&1 && break
	sleep 2
done
podman exec sanaei-3xui /app/x-ui setting -webBasePath "$PANEL_PATH" -subPath "/$SUB_PATH/" >/dev/null
podman restart sanaei-3xui >/dev/null

# Optional: systemd user units so it survives reboots (rootless).
if command -v systemctl >/dev/null && systemctl --user show-environment >/dev/null 2>&1; then
	mkdir -p ~/.config/systemd/user
	podman generate systemd --new --name sanaei --files --restart-policy=always >/dev/null 2>&1 || true
	mv -f pod-sanaei.service container-sanaei-3xui.service container-sanaei-caddy.service \
		~/.config/systemd/user/ 2>/dev/null || true
	systemctl --user daemon-reload || true
	systemctl --user enable pod-sanaei.service >/dev/null 2>&1 || true
	loginctl enable-linger "$USER" >/dev/null 2>&1 || true
fi

umask 077
cat > "$BASE/.secrets" <<EOF
PANEL_PATH=$PANEL_PATH
SUB_PATH=$SUB_PATH
PORT=$PORT
EOF

echo "Done. Panel:  http://127.0.0.1:$PORT/$PANEL_PATH/"
echo "Default login is admin/admin — change it immediately in the panel."
echo "Secrets saved in $BASE/.secrets (keep private)."
