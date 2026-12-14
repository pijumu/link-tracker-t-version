#!/bin/sh
set -eu
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" --set=replica_password="$REPLICATION_PASSWORD" --set=app_password="$APP_DB_PASSWORD" <<'SQL'
CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD :'replica_password';
CREATE ROLE tracker WITH LOGIN PASSWORD :'app_password';
GRANT CONNECT ON DATABASE scrapper TO tracker;
GRANT USAGE ON SCHEMA public TO tracker;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO tracker;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO tracker;
SQL
printf '\nhost replication replicator 172.30.20.0/24 scram-sha-256\n' >> "$PGDATA/pg_hba.conf"
