#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
if [ -e .env ] && [ -f .secrets/htpasswd ]; then
    echo 'Настройки уже существуют; ничего не перезаписано.'
    exit 0
fi
if [ -e .env ] || [ -e .secrets/htpasswd ]; then
    echo 'Настройки неполные: нужны .env и .secrets/htpasswd. Сохраните имеющиеся файлы под другими именами и повторите init.sh.' >&2
    exit 1
fi
umask 077
mkdir -p .secrets backups
web_password=$(openssl rand -hex 12)
cat > .env <<VARS
POSTGRES_USER=postgres
POSTGRES_PASSWORD=$(openssl rand -hex 24)
APP_DB_PASSWORD=$(openssl rand -hex 24)
REPLICATION_PASSWORD=$(openssl rand -hex 24)
REDIS_PASSWORD=$(openssl rand -hex 24)
WEB_USER=demo
WEB_PASSWORD=$web_password
WEB_PORT=8080
VARS
printf 'demo:%s\n' "$(printf '%s' "$web_password" | openssl passwd -apr1 -stdin)" > .secrets/htpasswd
# Nginx worker must be able to read the mounted password hash (parent directory stays private).
chmod 644 .secrets/htpasswd
printf 'Настройки созданы. Логин: demo. Пароль: значение WEB_PASSWORD в .env.\n'
