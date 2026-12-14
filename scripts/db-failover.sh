#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/common.sh
old=$(primary)
case "$old" in postgres-primary) new=postgres-standby;; *) new=postgres-primary;; esac
[ "$(sql "$new" 'SELECT pg_is_in_recovery()')" = t ] || { echo 'Нет standby' >&2; exit 1; }
echo 'Перед сбоем: состояние физической репликации'
sql "$old" "SELECT application_name || ':' || state || ':' || sync_state FROM pg_stat_replication"
# Ensure the standby has replayed all prior writes before injecting the crash.
lsn=$(sql "$old" 'SELECT pg_current_wal_lsn()')
for attempt in $(seq 1 30); do
    [ "$(sql "$new" "SELECT pg_last_wal_replay_lsn() >= '$lsn'::pg_lsn")" = t ] && break
    [ "$attempt" -lt 30 ] || { echo 'Standby не догнал primary' >&2; exit 1; }
    sleep 1
done
start=$(date +%s)
# Stop the old node before promotion: it must never return as a second writable primary.
mkdir -p .secrets
printf '%s\n' "$old" > .secrets/fenced-db
dc kill -s SIGKILL "$old"
sql "$new" 'SELECT pg_promote(true, 30)'
echo "Новый primary: $new; переключение заняло $(($(date +%s) - start)) с."
echo "Старый $old оставлен выключенным. Не запускайте его до scripts/db-rejoin.sh."
