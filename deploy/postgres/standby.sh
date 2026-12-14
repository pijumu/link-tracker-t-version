#!/bin/sh
set -eu
if [ ! -s "$PGDATA/PG_VERSION" ]; then
    mkdir -p "$PGDATA"
    chmod 700 "$PGDATA"
    chown postgres:postgres "$PGDATA"
    export PGPASSWORD="$REPLICATION_PASSWORD"
    until pg_isready -h postgres-primary -U "$POSTGRES_USER"; do sleep 2; done
    gosu postgres pg_basebackup -d 'host=postgres-primary user=replicator application_name=standby' -D "$PGDATA" -Fp -Xs -P -R
fi
exec docker-entrypoint.sh postgres
