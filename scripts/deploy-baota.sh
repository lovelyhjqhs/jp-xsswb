#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="${JP_WIKI_ROOT:-/www/wwwroot/jp.classout.asia}"
NODE_BIN="/www/server/nodejs/v26.15.0/bin/node"
NPM_BIN="/www/server/nodejs/v26.15.0/bin/npm"
STATUS_FILE="$ROOT/frontend/dist/deploy-status.txt"
export PATH="/www/server/nodejs/v26.15.0/bin:$ROOT/node_modules/.bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
export NODE_OPTIONS="${NODE_OPTIONS:---max-old-space-size=384}"
export UV_THREADPOOL_SIZE="${UV_THREADPOOL_SIZE:-2}"

LOCK_FILE="/var/lock/jp-wiki-deploy.lock"

# A network-stalled fetch must not keep the deployment lock forever. Only kill
# holders older than ten minutes, so healthy overlapping deployments still win.
if [[ -e "$LOCK_FILE" ]]; then
  for pid in $(fuser "$LOCK_FILE" 2>/dev/null || true); do
    pid="${pid%%[!0-9]*}"
    [[ -n "$pid" ]] || continue
    age="$(ps -o etimes= -p "$pid" 2>/dev/null | tr -d ' ')"
    if [[ "$age" =~ ^[0-9]+$ ]] && (( age > 600 )); then
      pkill -TERM -P "$pid" 2>/dev/null || true
      kill -TERM "$pid" 2>/dev/null || true
    fi
  done
  sleep 1
fi

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "Another JP Wiki deployment is already running; skipping this delivery."
  exit 0
fi

cd "$ROOT"
mkdir -p "$(dirname "$STATUS_FILE")"
printf 'deploying %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$STATUS_FILE"

on_error() {
  local status=$?
  printf 'failed at %s\nstep: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$BASH_COMMAND" > "$STATUS_FILE"
  exit "$status"
}

trap on_error ERR

fetch_frontend_artifact() {
  local commit fetched tmp attempt
  commit="$(git rev-parse HEAD)"
  for attempt in {1..24}; do
    if timeout 25s git fetch --quiet --force https://ghfast.top/https://github.com/lovelyhjqhs/jp-xsswb.git deploy-dist:refs/remotes/origin/deploy-dist 2>/dev/null \
      || timeout 25s git fetch --quiet --force origin deploy-dist:refs/remotes/origin/deploy-dist 2>/dev/null; then
      fetched="$(git show origin/deploy-dist:deploy-commit.txt 2>/dev/null || true)"
      if [[ "$fetched" == "$commit" ]]; then
        tmp="$(mktemp -d /tmp/jp-wiki-dist.XXXXXX)"
        if git archive --format=tar origin/deploy-dist | tar -xf - -C "$tmp" && [[ -f "$tmp/index.html" ]]; then
          rm -rf "$ROOT/frontend/dist"
          mkdir -p "$ROOT/frontend/dist"
          cp -a "$tmp/." "$ROOT/frontend/dist/"
          rm -rf "$tmp"
          echo "Using GitHub Actions frontend artifact for $commit"
          return 0
        fi
        rm -rf "$tmp"
      fi
    fi
    sleep 5
  done
  echo "Timed out waiting for deploy-dist artifact for $commit" >&2
  return 1
}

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
fetch_frontend_artifact

mkdir -p backend/uploads backend/private-uploads
chown -R www:www "$ROOT"

bash "$ROOT/scripts/install-server-services.sh"
bash "$ROOT/scripts/restart-baota.sh"

install -m 644 "$ROOT/deploy/baota/jp.classout.asia.conf" /www/server/panel/vhost/nginx/jp.classout.asia.conf
/www/server/nginx/sbin/nginx -t -c /www/server/nginx/conf/nginx.conf
systemctl reload bt-nginx

trap - ERR
printf 'success %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$STATUS_FILE"
