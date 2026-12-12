#!/usr/bin/env bash
PATH=/www/server/nodejs/v26.15.0/bin:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
export PATH

exec /usr/bin/sudo -n /usr/bin/systemctl restart campus-www-backend.service
