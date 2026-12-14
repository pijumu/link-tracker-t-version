#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
sh scripts/init.sh
# Avoid reviving a fenced old primary after a demonstration of failover.
. scripts/common.sh
if [ -s .secrets/fenced-db ]; then
    echo 'После failover сначала выполните sh scripts/db-rejoin.sh; старый primary заблокирован.' >&2
    exit 1
fi
for node in postgres-primary postgres-standby; do
    if [ "$(sql "$node" 'SELECT NOT pg_is_in_recovery()' 2>/dev/null || true)" = t ]; then
        case "$node" in postgres-primary) other=postgres-standby;; *) other=postgres-primary;; esac
        if [ -n "$(dc ps -aq "$other")" ] && [ -z "$(dc ps --status running -q "$other")" ]; then
            echo 'Есть остановленный узел БД. Сначала безопасно верните его: sh scripts/db-rejoin.sh' >&2
            exit 1
        fi
    fi
done
dc up -d --build --wait --wait-timeout 240
printf 'Link Tracker запущен. Адрес: http://localhost:%s. Логин demo, пароль WEB_PASSWORD в .env.\n' "$(sed -n 's/^WEB_PORT=//p' .env)"
