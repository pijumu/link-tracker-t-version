#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
echo '=== HTTP, PostgreSQL CRUD, Redis, Kafka ==='
python3 scripts/smoke.py
echo '=== Firewall allow / deny / break / recover ==='
sh scripts/firewall-demo.sh
echo '=== PostgreSQL crash and promotion ==='
sh scripts/db-failover.sh
python3 scripts/smoke.py --read-only
python3 scripts/smoke.py
echo '=== Rejoin fenced node as standby ==='
sh scripts/db-rejoin.sh
echo '=== Kafka leader crash and delivery ==='
sh scripts/kafka-failover.sh
echo '=== PostgreSQL backup and restore ==='
backup=$(sh scripts/backup.sh)
sh scripts/restore.sh "$backup"
echo '=== Final service health ==='
docker compose ps
echo 'PASS: all deployment scenarios'
