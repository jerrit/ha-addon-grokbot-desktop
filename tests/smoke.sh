#!/usr/bin/env bash
# Start the add-on image and check the desktop, the signed install, and the watchdog.
# Sign-in cannot be completed here: it needs an interactive Cursor account in the
# desktop browser, and the grokbot:// return has to land in that same session.
set -euo pipefail

IMAGE="${GROKBOT_IMAGE:-grokbot-addon:test}"
NAME="${GROKBOT_SMOKE_NAME:-grokbot-smoke}"
DATA="${GROKBOT_SMOKE_DATA:-$(mktemp -d)}"
PASSWORD="${GROKBOT_SMOKE_PASSWORD:-smoke-test}"
KEEP="${GROKBOT_SMOKE_KEEP:-0}"

if docker info >/dev/null 2>&1; then
  DOCKER=(docker)
else
  DOCKER=(sudo docker)
fi

cleanup() {
  if [[ "$KEEP" != 1 ]]; then
    "${DOCKER[@]}" rm -f "$NAME" >/dev/null 2>&1 || true
  else
    echo "container $NAME left running, data $DATA"
  fi
}
trap cleanup EXIT

mkdir -p "$DATA"
cat >"$DATA/options.json" <<EOF
{
  "auto_update": true,
  "timezone": "Etc/UTC",
  "desktop_password": "$PASSWORD",
  "resolution": "1280x720"
}
EOF

"${DOCKER[@]}" rm -f "$NAME" >/dev/null 2>&1 || true
# Default /dev/shm (64MB), matching a Home Assistant add-on. Electron is told
# to use /tmp instead.
"${DOCKER[@]}" run -d --name "$NAME" \
  -p 127.0.0.1:3001:3001 \
  -p 127.0.0.1:8099:8099 \
  -v "$DATA:/config" \
  "$IMAGE" >/dev/null

echo "waiting for the direct desktop on https://127.0.0.1:3001"
direct=""
for _ in $(seq 1 90); do
  direct="$(curl -k -s -o /dev/null -w '%{http_code}' --max-time 3 https://127.0.0.1:3001/ || true)"
  if [[ "$direct" == "401" || "$direct" == "200" ]]; then
    break
  fi
  sleep 2
done
echo "direct without password: $direct"
[[ "$direct" == "401" ]] || {
  echo "expected 401 from the password-protected direct port" >&2
  "${DOCKER[@]}" logs "$NAME" 2>&1 | tail -80 >&2
  exit 1
}

authed="$(curl -k -s -o /tmp/grokbot-desktop.html -w '%{http_code}' --max-time 10 -u "desktop:${PASSWORD}" https://127.0.0.1:3001/)"
echo "direct with password: $authed"
[[ "$authed" == "200" ]] || exit 1
grep -q 'src="./assets/' /tmp/grokbot-desktop.html || {
  echo "desktop HTML does not use relative asset URLs, so Ingress would break" >&2
  cat /tmp/grokbot-desktop.html >&2
  exit 1
}

# Ingress listener allows only the Supervisor and localhost inside the container.
# A published-port request arrives from the Docker bridge and must be rejected.
outside="$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 http://127.0.0.1:8099/ || true)"
echo "ingress from outside the container: $outside"
[[ "$outside" == "403" ]] || {
  echo "ingress port should refuse non-Supervisor clients" >&2
  exit 1
}

inside="$("${DOCKER[@]}" exec "$NAME" curl -s -o /tmp/ingress.html -w '%{http_code}' --max-time 10 http://127.0.0.1:8099/)"
echo "ingress from inside, no password typed: $inside"
[[ "$inside" == "200" ]] || {
  echo "ingress should inject the desktop password and return the page" >&2
  exit 1
}
"${DOCKER[@]}" exec "$NAME" grep -q 'src="./assets/' /tmp/ingress.html

rel="$("${DOCKER[@]}" exec "$NAME" grep -oE 'src="\./assets/[^"]+"' /tmp/ingress.html | head -1)"
rel="${rel#src=\"}"
rel="${rel%\"}"
asset="/${rel#./}"
asset_code="$("${DOCKER[@]}" exec "$NAME" curl -s -o /dev/null -w '%{http_code}' --max-time 10 "http://127.0.0.1:8099${asset}")"
echo "ingress asset ${asset}: $asset_code"
[[ "$asset_code" == "200" ]] || exit 1

ws="$("${DOCKER[@]}" exec "$NAME" curl -s -o /dev/null -w '%{http_code}' --max-time 10 \
  -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
  -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' \
  http://127.0.0.1:8099/api/websockets || true)"
echo "websocket upgrade: $ws"
[[ "$ws" != "404" && "$ws" != "000" ]] || {
  echo "websocket path is missing" >&2
  exit 1
}

echo "waiting for Grok Bot to install and stay running"
found=0
for _ in $(seq 1 60); do
  if "${DOCKER[@]}" exec "$NAME" pgrep -x grok-bot >/dev/null; then
    found=1
    break
  fi
  sleep 3
done
[[ "$found" == 1 ]] || {
  echo "grok-bot process did not stay up" >&2
  "${DOCKER[@]}" logs "$NAME" 2>&1 | tail -120 >&2
  "${DOCKER[@]}" exec "$NAME" tail -40 /config/.cache/grokbot/watchdog.log >&2 || true
  exit 1
}

"${DOCKER[@]}" exec "$NAME" test -x "/config/.local/opt/grok-bot/current/grok-bot"
"${DOCKER[@]}" exec "$NAME" test -f "/config/.local/share/applications/grok-bot.desktop"
"${DOCKER[@]}" exec "$NAME" grep -q 'x-scheme-handler/grokbot=grok-bot.desktop' /config/.config/mimeapps.list
"${DOCKER[@]}" exec "$NAME" grep -q 'x-scheme-handler/https=chromium.desktop' /config/.config/mimeapps.list
check="$("${DOCKER[@]}" exec "$NAME" /usr/local/bin/install-grokbot --check || true)"
echo "$check"
printf '%s\n' "$check" | grep -q 'up to date'

echo "killing Grok Bot to check the watchdog"
before="$("${DOCKER[@]}" exec "$NAME" pgrep -x grok-bot | head -1)"
"${DOCKER[@]}" exec "$NAME" kill -9 "$before"
relaunched=""
for _ in $(seq 1 20); do
  relaunched="$("${DOCKER[@]}" exec "$NAME" pgrep -x grok-bot | head -1 || true)"
  if [[ -n "$relaunched" && "$relaunched" != "$before" ]]; then
    break
  fi
  relaunched=""
  sleep 1
done
echo "watchdog pid ${before} -> ${relaunched:-none}"
[[ -n "$relaunched" && "$relaunched" != "$before" ]] || {
  echo "watchdog did not relaunch Grok Bot" >&2
  "${DOCKER[@]}" exec "$NAME" tail -20 /config/.cache/grokbot/watchdog.log >&2 || true
  exit 1
}

# The login directory is created when the app starts. It lives on /data.
"${DOCKER[@]}" exec "$NAME" sh -c 'ls -d /config/.config/"Grok Bot"'
test -d "$DATA/.config/Grok Bot"

echo
echo "Smoke test passed."
echo "Not verified: signing in. That has to be done by a person in the desktop's Chromium window, because the grokbot:// link must return to the app inside the container."
