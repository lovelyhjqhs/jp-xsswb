#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="${JP_WIKI_ROOT:-/www/wwwroot/jp.classout.asia}"
NODE_BIN="/www/server/nodejs/v26.15.0/bin/node"
NPM_BIN="/www/server/nodejs/v26.15.0/bin/npm"
STATUS_FILE="$ROOT/frontend/dist/deploy-status.txt"
export PATH="/www/server/nodejs/v26.15.0/bin:$ROOT/node_modules/.bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

cd "$ROOT"
mkdir -p "$(dirname "$STATUS_FILE")"
printf 'deploying %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$STATUS_FILE"

on_error() {
  local status=$?
  printf 'failed at %s\nstep: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$BASH_COMMAND" > "$STATUS_FILE"
  exit "$status"
}

trap on_error ERR

lock_hash="$(sha256sum package-lock.json | awk '{print $1}')"
stamp="$ROOT/node_modules/.jp-lock-hash"
if [[ ! -d node_modules || ! -x node_modules/.bin/vite || "$(cat "$stamp" 2>/dev/null || true)" != "$lock_hash" ]]; then
  PRISMA_SKIP_POSTINSTALL_GENERATE=true "$NPM_BIN" ci --registry=https://registry.npmmirror.com --no-audit --no-fund
  printf '%s\n' "$lock_hash" > "$stamp"
fi

pushd "$ROOT/backend"
"$NPM_BIN" exec --yes --package=node@22.24.0 -- node --version
"$NPM_BIN" exec --yes --package=node@22.24.0 -- node ../node_modules/prisma/build/index.js generate --schema ./prisma/schema.prisma
"$NPM_BIN" exec --yes --package=node@22.24.0 -- node ../node_modules/prisma/build/index.js db execute --file ./prisma/recovery/remove_failed_area_item_numbers.sql --schema ./prisma/schema.prisma

MIGRATION_STATUS_LOG="$ROOT/migration-status.log"
if ! "$NPM_BIN" exec --yes --package=node@22.24.0 -- node ../node_modules/prisma/build/index.js migrate status --schema ./prisma/schema.prisma > "$MIGRATION_STATUS_LOG" 2>&1; then
  if grep -Fq '20261212090000_area_item_numbers' "$MIGRATION_STATUS_LOG" && grep -Fqi 'failed' "$MIGRATION_STATUS_LOG"; then
    "$NPM_BIN" exec --yes --package=node@22.24.0 -- node ../node_modules/prisma/build/index.js db execute --file ./prisma/recovery/remove_failed_area_item_numbers.sql --schema ./prisma/schema.prisma
  elif grep -Fq 'have not yet been applied' "$MIGRATION_STATUS_LOG"; then
    :
  else
    {
      printf 'failed at %s\n\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
      sed -E 's#mysql://[^[:space:]]+#mysql://REDACTED#g' "$MIGRATION_STATUS_LOG" | tail -80
    } > "$STATUS_FILE"
    exit 1
  fi
fi

if ! "$NPM_BIN" exec --yes --package=node@22.24.0 -- node ../node_modules/prisma/build/index.js migrate deploy --schema ./prisma/schema.prisma > "$ROOT/migration-deploy.log" 2>&1; then
  {
    printf 'failed at %s\n\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    sed -E 's#mysql://[^[:space:]]+#mysql://REDACTED#g' "$ROOT/migration-deploy.log" | tail -80
  } > "$STATUS_FILE"
  exit 1
fi
popd
"$NPM_BIN" run db:content
"$NPM_BIN" run build:frontend

mkdir -p backend/uploads backend/private-uploads
chown -R www:www "$ROOT"

bash "$ROOT/scripts/restart-baota.sh"

install -m 644 "$ROOT/deploy/baota/jp.classout.asia.conf" /www/server/panel/vhost/nginx/jp.classout.asia.conf
/www/server/nginx/sbin/nginx -t -c /www/server/nginx/conf/nginx.conf
/etc/init.d/nginx reload

trap - ERR
printf 'success %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$STATUS_FILE"
