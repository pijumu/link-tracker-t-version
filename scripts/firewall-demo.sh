#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/common.sh
fw() { dc exec -T scrapper-net iptables "$@"; }
echo 'Все правила IPv4 / IPv6 в пространстве сети Scrapper:'
dc exec -T scrapper-net iptables-save
dc exec -T scrapper-net ip6tables-save
echo 'Разрешено: Scrapper -> PostgreSQL:5432'
dc exec -T scrapper-net nc -z -w 3 postgres-primary 5432
echo 'Запрещено: Scrapper -> Kafka controller:9093'
if dc exec -T scrapper-net nc -z -w 3 kafka-1 9093; then echo 'FAIL: запрет не работает' >&2; exit 1; fi
echo 'Сегментация: Bot -> PostgreSQL запрещено'
if dc exec -T bot timeout 3 bash -c '</dev/tcp/172.30.20.10/5432'; then echo 'FAIL: сеть БД доступна Bot' >&2; exit 1; fi
cleanup() { fw -D TRACKER_OUT -d 172.30.20.0/24 -p tcp --dport 5432 -j REJECT; }
trap cleanup EXIT INT TERM
# Insert before ESTABLISHED to interrupt even pooled DB connections.
fw -I TRACKER_OUT 1 -d 172.30.20.0/24 -p tcp --dport 5432 -j REJECT
python3 scripts/smoke.py --expect-db-failure
cleanup
trap - EXIT INT TERM
python3 scripts/smoke.py --read-only
echo 'PASS: запрет легитимного трафика вызвал ошибку; правило восстановлено.'
