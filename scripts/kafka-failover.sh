#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
. scripts/common.sh
describe() { dc exec -T "$1" /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --describe --topic link-update; }
metadata=$(describe kafka-1)
printf '%s\n' "$metadata"
# Stop an actual partition leader, not an arbitrary non-leader.
leader=$(printf '%s\n' "$metadata" | awk '/Partition: 0[[:space:]]/ {for(i=1;i<=NF;i++) if($i=="Leader:") print $(i+1)}')
case "$leader" in 1|2|3) ;; *) echo 'Не определён лидер' >&2; exit 1;; esac
node="kafka-$leader"
cleanup() { dc start "$node"; }
trap cleanup EXIT INT TERM
dc kill -s SIGKILL "$node"
python3 scripts/smoke.py --broker-only
for survivor in kafka-1 kafka-2 kafka-3; do
    [ "$survivor" = "$node" ] || { describe "$survivor"; break; }
done
cleanup
trap - EXIT INT TERM
echo 'PASS: событие опубликовано и обработано при выключенном лидере; узел запущен снова.'
