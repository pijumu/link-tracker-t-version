#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/common.sh
source=$(primary)
case "$source" in postgres-primary) target=postgres-standby;; *) target=postgres-primary;; esac
[ -z "$(dc ps --status running -q "$target")" ] || { echo 'Возвращаемый узел должен быть остановлен' >&2; exit 1; }
# Keep the old data directory for inspection; only replace it with a base backup after fencing.
dc run --rm --no-deps --entrypoint sh -e SOURCE_NODE="$source" "$target" -ec '
  if [ -d "$PGDATA" ]; then mv "$PGDATA" "${PGDATA}.fenced.$(date +%s)"; fi
  mkdir -p "$PGDATA"
  chmod 700 "$PGDATA"
  chown postgres:postgres "$PGDATA"
  export PGPASSWORD="$REPLICATION_PASSWORD"
  gosu postgres pg_basebackup -d "host=$SOURCE_NODE user=replicator application_name=standby" -D "$PGDATA" -Fp -Xs -R
'
dc start "$target"
for attempt in $(seq 1 30); do
    [ "$(sql "$target" 'SELECT pg_is_in_recovery()' 2>/dev/null || true)" = t ] && break
    [ "$attempt" -lt 30 ] || exit 1
    sleep 2
done
sql "$source" 'SELECT application_name, state, sync_state FROM pg_stat_replication'
: > .secrets/fenced-db
echo "$target вернулся как standby. Старая копия сохранена рядом с PGDATA."
