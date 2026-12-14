#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/common.sh
file=${1:?Usage: sh scripts/restore.sh backups/FILE.dump}
[ -f "$file" ] || { echo 'Файл не найден' >&2; exit 1; }
node=$(primary)
# A fresh database: never overwrites the working application or an earlier restore.
database="restore_$(date -u +%Y%m%d_%H%M%S)"
dc exec -T "$node" sh -c 'createdb -U "$POSTGRES_USER" "$1"' sh "$database"
dc exec -T "$node" sh -c 'pg_restore --exit-on-error --no-owner -U "$POSTGRES_USER" -d "$1"' sh "$database" < "$file"
dc exec -T "$node" sh -c 'psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$1" -c "SELECT id, chat_id, url_id, tags FROM link ORDER BY id"' sh "$database"
printf 'Восстановлено в %s на %s. Рабочая БД не перезаписывалась.\n' "$database" "$node"
