#!/usr/bin/env bash
set -Eeuo pipefail

OUT="${1:-docs/lab-reports/artifacts/lr2-db-overload.log}"
CLIENT_LOG="$(mktemp)"
mkdir -p "$(dirname "$OUT")"
trap 'rm -f "$CLIENT_LOG"' EXIT

# Only the disposable test database is used. It has max_connections=20 and a
# 0.5-CPU limit; 48 concurrent sessions deliberately exhaust its connection slots.
docker compose --profile test up -d --force-recreate --wait test-db

set +e
docker compose exec -T test-db sh -c '
  for i in $(seq 1 48); do
    (PGAPPNAME="lr2_overload_$i" psql -X -v ON_ERROR_STOP=1 -U vargod_test -d vargod_test \
      -c "SELECT pg_sleep(8)" >"/tmp/lr2-overload-$i.log" 2>&1) &
  done
  wait || true
  for log in /tmp/lr2-overload-*.log; do
    echo "--- $log ---"
    cat "$log"
    rm -f "$log"
  done
' > "$CLIENT_LOG" 2>&1
client_runner_status=$?
set -e

server_log="$(docker compose --profile test logs --no-color test-db)"
{
  echo "LR2 PostgreSQL connection saturation"
  echo "Configuration: max_connections=20; test-db CPU limit=0.5; 48 concurrent pg_sleep(8) sessions."
  echo "Load runner exit status: $client_runner_status"
  echo
  echo "--- Client results ---"
  cat "$CLIENT_LOG"
  echo
  echo "--- PostgreSQL server log ---"
  echo "$server_log"
} > "$OUT"

rejected="$(rg -c 'remaining connection slots are reserved|too many clients already' "$OUT" || true)"
completed="$(rg -c 'pg_sleep' "$OUT" || true)"
echo "Saved load and server logs to $OUT"
echo "PostgreSQL connection-limit rejections recorded: ${rejected:-0}"
echo "Client query records in combined log: ${completed:-0}"
if [ -z "$rejected" ]; then
  echo "No connection-limit rejection found; inspect $OUT and adjust the concurrency for this machine." >&2
  exit 1
fi
if docker compose --profile test exec -T test-db pg_isready -U vargod_test -d vargod_test >/dev/null; then
  echo "The test database accepted connections again after the burst."
else
  echo "test-db did not recover after the burst; inspect $OUT." >&2
  exit 1
fi
