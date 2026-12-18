#!/usr/bin/env bash
set -Eeuo pipefail

OUT="${1:-docs/lab-reports/artifacts/lr2-db-failure.log}"
CLIENT_LOG="$(mktemp)"
PGCTL_LOG="$(mktemp)"
mkdir -p "$(dirname "$OUT")"
trap 'rm -f "$CLIENT_LOG" "$PGCTL_LOG"' EXIT

# This is an isolated PostgreSQL with no persistent volume. Keep it stopped
# after the demo so `docker compose logs test-db` continues to show the event.
docker compose --profile test up -d --force-recreate --wait test-db

# Start a query that remains active until we terminate the PostgreSQL server.
docker compose exec -T test-db sh -c \
  'PGAPPNAME=lr2_failure_demo psql -X -v ON_ERROR_STOP=1 -U vargod_test -d vargod_test -c "SELECT pg_sleep(120)"' \
  >"$CLIENT_LOG" 2>&1 &
client_pid=$!

backend_pid=""
for _ in $(seq 1 30); do
  backend_pid="$(docker compose exec -T test-db psql -X -A -t -U vargod_test -d vargod_test \
    -c "SELECT pid FROM pg_stat_activity WHERE application_name = 'lr2_failure_demo' AND state = 'active' LIMIT 1" \
    2>/dev/null | tr -d '\r' || true)"
  [ -n "$backend_pid" ] && break
  sleep 1
done

if [ -z "$backend_pid" ]; then
  echo "Could not find the active demo query; leaving test-db available for inspection." >&2
  exit 1
fi

echo "Stopping PostgreSQL immediately while backend PID $backend_pid is running."
set +e
docker compose exec -T --user postgres test-db pg_ctl -D /var/lib/postgresql/data -m immediate -w stop \
  >"$PGCTL_LOG" 2>&1
shutdown_exec_status=$?
wait "$client_pid"
client_status=$?
set -e

{
  echo "LR2 PostgreSQL failure injection"
  echo "Killed active backend PID: $backend_pid"
  echo "Docker exec status for pg_ctl during postmaster shutdown: $shutdown_exec_status"
  echo "Client psql exit status after database shutdown: $client_status"
  echo
  echo "--- pg_ctl request ---"
  cat "$PGCTL_LOG"
  echo
  echo "--- Client/test-side failure ---"
  cat "$CLIENT_LOG"
  echo
  echo "--- PostgreSQL server log ---"
  docker compose logs --no-color test-db
} > "$OUT"

echo "Saved client and PostgreSQL logs to $OUT"
if ! rg -q 'received immediate shutdown request|database system is shut down|terminating connection' "$OUT"; then
  echo "Expected PostgreSQL shutdown record was not found in $OUT" >&2
  exit 1
fi
echo "Confirmed PostgreSQL logged the forced shutdown; test-db is stopped."
