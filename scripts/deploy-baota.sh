#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="${JP_WIKI_ROOT:-/www/wwwroot/jp.classout.asia}"
NODE_BIN="/www/server/nodejs/v26.15.0/bin/node"
NPM_BIN="/www/server/nodejs/v26.15.0/bin/npm"
export PATH="/www/server/nodejs/v26.15.0/bin:$ROOT/node_modules/.bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

cd "$ROOT"

lock_hash="$(sha256sum package-lock.json | awk '{print $1}')"
stamp="$ROOT/node_modules/.jp-lock-hash"
if [[ ! -d node_modules || ! -x node_modules/.bin/vite || "$(cat "$stamp" 2>/dev/null || true)" != "$lock_hash" ]]; then
  "$NPM_BIN" ci --registry=https://registry.npmmirror.com --no-audit --no-fund
  printf '%s\n' "$lock_hash" > "$stamp"
fi

"$NPM_BIN" run db:generate
"$NPM_BIN" run db:deploy
"$NPM_BIN" run build:frontend

mkdir -p backend/uploads backend/private-uploads
chown -R www:www "$ROOT"

bash "$ROOT/scripts/restart-baota.sh"

install -m 644 "$ROOT/deploy/baota/jp.classout.asia.conf" /www/server/panel/vhost/nginx/jp.classout.asia.conf
/www/server/nginx/sbin/nginx -t -c /www/server/nginx/conf/nginx.conf
/etc/init.d/nginx reload
