#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="${JP_WIKI_ROOT:-/www/wwwroot/jp.classout.asia}"
NODE_BIN="${JP_WIKI_NODE_BIN:-/www/server/nodejs/v26.15.0/bin/node}"
PID_FILE="/www/server/nodejs/vhost/pids/jp_classout_asia.pid"
LOG_FILE="/www/wwwlogs/nodejs/jp_classout_asia.log"

mkdir -p "$(dirname "$PID_FILE")" "$(dirname "$LOG_FILE")"
touch "$LOG_FILE"
chown www:www "$LOG_FILE"

if systemctl list-unit-files jp-wiki-backend.service >/dev/null 2>&1; then
  systemctl restart jp-wiki-backend.service
  for _ in {1..30}; do
    if curl -fsS --max-time 2 http://127.0.0.1:3001/api/health >/dev/null 2>&1; then
      echo "JP Wiki backend service is healthy on port 3001"
      exit 0
    fi
    sleep 1
  done
  journalctl -u jp-wiki-backend.service -n 80 --no-pager >&2
  exit 1
fi

if [[ -f "$PID_FILE" ]]; then
  old_pid="$(cat "$PID_FILE" 2>/dev/null || true)"
  if [[ "$old_pid" =~ ^[0-9]+$ ]] && kill -0 "$old_pid" 2>/dev/null; then
    kill "$old_pid"
    for _ in {1..20}; do
      kill -0 "$old_pid" 2>/dev/null || break
      sleep 0.25
    done
  fi
fi

run_uid="$(id -u www)"
run_gid="$(id -g www)"
cd "$ROOT/backend"
export NODE_OPTIONS="${NODE_OPTIONS:---max-old-space-size=384}"
nohup setpriv --reuid="$run_uid" --regid="$run_gid" --init-groups \
  "$NODE_BIN" --env-file=.env src/server.js >> "$LOG_FILE" 2>&1 &
node_pid="$!"
echo "$node_pid" > "$PID_FILE"
chown www:www "$PID_FILE"

for _ in {1..30}; do
  if curl -fsS --max-time 2 http://127.0.0.1:3001/api/health >/dev/null 2>&1; then
    echo "JP Wiki backend is healthy on port 3001 (PID $node_pid)"
    exit 0
  fi
  sleep 1
done

tail -80 "$LOG_FILE" >&2
exit 1
