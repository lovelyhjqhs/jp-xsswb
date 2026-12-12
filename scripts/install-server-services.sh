#!/usr/bin/env bash
set -Eeuo pipefail

JP_ROOT="/www/wwwroot/jp.classout.asia"
WWW_ROOT="/www/wwwroot/www.classout.asia"

mkdir -p /www/wwwlogs/nodejs /etc/systemd/system
install -m 644 "$JP_ROOT/deploy/systemd/jp-wiki-backend.service" /etc/systemd/system/jp-wiki-backend.service
install -m 644 "$JP_ROOT/deploy/systemd/campus-www-backend.service" /etc/systemd/system/campus-www-backend.service
install -m 644 "$JP_ROOT/deploy/systemd/bt-nginx.service" /etc/systemd/system/bt-nginx.service
install -m 644 "$JP_ROOT/deploy/systemd/jp-wiki-health.service" /etc/systemd/system/jp-wiki-health.service
install -m 644 "$JP_ROOT/deploy/systemd/jp-wiki-health.timer" /etc/systemd/system/jp-wiki-health.timer
install -m 755 "$JP_ROOT/scripts/jp-wiki-healthcheck.sh" /usr/local/sbin/jp-wiki-healthcheck.sh
install -m 440 "$JP_ROOT/deploy/systemd/campus-node-services.sudoers" /etc/sudoers.d/campus-node-services
install -m 755 "$JP_ROOT/deploy/baota/jp_classout_asia.sh" /www/server/nodejs/vhost/scripts/jp_classout_asia.sh
install -m 755 "$JP_ROOT/deploy/baota/www_classout_asia.sh" /www/server/nodejs/vhost/scripts/www_classout_asia.sh

systemctl daemon-reload
systemctl disable --now nginx >/dev/null 2>&1 || true
systemctl enable --now bt-nginx

stop_legacy_node() {
  local project_root="$1"
  local pid cwd
  for pid in $(pgrep -f -- '--env-file=.env src/server.js' 2>/dev/null || true); do
    cwd="$(readlink -f "/proc/$pid/cwd" 2>/dev/null || true)"
    if [[ "$cwd" == "$project_root/backend" ]]; then
      kill "$pid" 2>/dev/null || true
    fi
  done
}

systemctl enable jp-wiki-backend.service campus-www-backend.service >/dev/null
if ! systemctl is-active --quiet jp-wiki-backend.service; then
  stop_legacy_node "$JP_ROOT"
  systemctl start jp-wiki-backend.service
fi
if ! systemctl is-active --quiet campus-www-backend.service; then
  stop_legacy_node "$WWW_ROOT"
  systemctl start campus-www-backend.service
fi

systemctl enable --now jp-wiki-health.timer >/dev/null
echo "Server services are installed and enabled."
