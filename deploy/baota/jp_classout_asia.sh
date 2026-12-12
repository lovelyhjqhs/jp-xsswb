#!/usr/bin/env bash
PATH=/www/wwwroot/jp.classout.asia/node_modules/.bin:/www/server/nodejs/v26.15.0/bin:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin:~/bin
export PATH
export NODE_PROJECT_NAME="jp_classout_asia"

exec /usr/bin/sudo -n /usr/bin/systemctl restart jp-wiki-backend.service
