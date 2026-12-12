#!/usr/bin/env bash
set -u

LOG_FILE="/var/log/jp-wiki-health.log"
MAX_BYTES=$((5 * 1024 * 1024))

# Do not call this a failed healthcheck while a deployment is replacing
# services or frontend files. Deployment and healthcheck share this lock.
exec 8>/var/lock/jp-wiki-deploy.lock
if ! flock -n 8; then
  printf '%s action=skip reason=deployment_in_progress\n' "$(date -Is)" >> "$LOG_FILE"
  exit 0
fi

if [[ -f "$LOG_FILE" ]] && (( $(stat -c %s "$LOG_FILE") > MAX_BYTES )); then
  tail -n 2000 "$LOG_FILE" > "${LOG_FILE}.tmp"
  mv "${LOG_FILE}.tmp" "$LOG_FILE"
fi

timestamp="$(date -Is)"
load="$(cut -d ' ' -f 1-3 /proc/loadavg)"
memory="$(free -m | awk '/^Mem:/ {print $3 "/" $2 " MiB"}')"
swap="$(free -m | awk '/^Swap:/ {print $3 "/" $2 " MiB"}')"
disk="$(df -h / | awk 'NR==2 {print $5}')"
printf '%s load=%s memory=%s swap=%s disk=%s\n' "$timestamp" "$load" "$memory" "$swap" "$disk" >> "$LOG_FILE"

check_service() {
  local name="$1"
  local url="$2"
  if ! curl -fsS --max-time 5 "$url" >/dev/null 2>&1; then
    printf '%s service=%s action=restart reason=healthcheck_failed\n' "$timestamp" "$name" >> "$LOG_FILE"
    systemctl restart "$name"
    sleep 3
    if ! curl -fsS --max-time 5 "$url" >/dev/null 2>&1; then
      printf '%s service=%s action=failed reason=still_unhealthy\n' "$timestamp" "$name" >> "$LOG_FILE"
    fi
  fi
}

check_service jp-wiki-backend http://127.0.0.1:3001/api/health
check_service campus-www-backend http://127.0.0.1:3000/api/health
