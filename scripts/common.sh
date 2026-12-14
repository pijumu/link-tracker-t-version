#!/bin/sh
# Source after changing into the repository root.
set -eu
[ -f .env ] || { echo 'Сначала: sh scripts/init.sh' >&2; exit 1; }
dc() { docker compose "$@"; }
sql() { dc exec -T "$1" sh -c 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d scrapper -Atc "$1"' sh "$2"; }
primary() {
    for node in postgres-primary postgres-standby; do
        if [ "$(sql "$node" 'SELECT NOT pg_is_in_recovery()' 2>/dev/null || true)" = t ]; then
            printf '%s\n' "$node"
            return
        fi
    done
    echo 'Не найден работающий primary' >&2
    return 1
}
