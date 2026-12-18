#!/usr/bin/env bash
set -Eeuo pipefail

RATE="${1:-200}"
DURATION="${DURATION:-2m}"
RESULT_NAME="lr8-mock"
OUT_DIR="load-results/$RESULT_NAME"
mkdir -p "$OUT_DIR"

bash scripts/build-local-api-image.sh
VARGOD_TRACING_ENABLED=false VARGOD_LOG_LEVEL=INFO \
  VARGOD_GEOLOCATION_BASE_URL=http://geolocation-mock:8080 \
  docker compose up --no-build -d db geolocation-mock api

for attempt in $(seq 1 60); do
  if curl --connect-timeout 2 --max-time 4 -fsS http://localhost:8080/actuator/health >/dev/null; then
    break
  fi
  sleep 2
done
curl -fsS http://localhost:8080/actuator/health >/dev/null

bash load/collect-resources.sh "$OUT_DIR" &
collector_pid=$!
stop_collector() {
  if [[ -n "${collector_pid:-}" ]]; then
    kill "$collector_pid" 2>/dev/null || true
    wait "$collector_pid" 2>/dev/null || true
    collector_pid=""
  fi
}
trap stop_collector EXIT INT TERM

set +e
LOAD_MODE=geo LOAD_RATE="$RATE" LOAD_DURATION="$DURATION" LOAD_RESULT_NAME="$RESULT_NAME" \
  docker compose --profile load run --no-deps --rm k6 run \
    --out "json=/results/$RESULT_NAME/k6-timeseries.json" \
    '--summary-trend-stats=avg,min,med,max,p(90),p(95),p(99)' \
    --summary-export="/results/$RESULT_NAME/k6-summary.json" \
    /scripts/scenarios.js
k6_status=$?
set -e

stop_collector
python3 load/summarize_resources.py "$OUT_DIR/docker-stats.csv" >/dev/null
python3 load/summarize_k6_timeseries.py \
  --k6-json "$OUT_DIR/k6-timeseries.json" \
  --resources-csv "$OUT_DIR/docker-stats.csv" \
  --output-dir "$OUT_DIR" \
  --title "LR8 mock $RATE RPS"
python3 - "$OUT_DIR/k6-timeseries.json" <<'PY'
import gzip
import sys
from pathlib import Path

path = Path(sys.argv[1])
with path.open("rb") as source, gzip.open(str(path) + ".gz", "wb", compresslevel=9) as target:
    target.writelines(source)
path.unlink()
PY
exit "$k6_status"
