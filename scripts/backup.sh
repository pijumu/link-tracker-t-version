#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/common.sh
umask 077
mkdir -p backups
node=$(primary)
file="backups/scrapper-$(date -u +%Y%m%dT%H%M%SZ).dump"
[ ! -e "$file" ] || { echo 'Файл уже существует; повторите через секунду' >&2; exit 1; }
dc exec -T "$node" sh -c 'exec pg_dump -U "$POSTGRES_USER" -d scrapper -Fc' > "$file.part"
mv "$file.part" "$file"
printf '%s\n' "$file"
