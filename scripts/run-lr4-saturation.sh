#!/usr/bin/env bash
set -Eeuo pipefail

RESULT_NAME="${LOAD_RESULT_NAME:-lr4-overload-recovery}"
OUT_DIR="load-results/$RESULT_NAME"
CAPACITY_RATES="${CAPACITY_RATES:-6000,6000}"
CAPACITY_STEP="${CAPACITY_STEP:-10s}"
MAX_VUS="${MAX_VUS:-6000}"
PREALLOCATED_VUS="${PREALLOCATED_VUS:-2500}"
K6_CPUS="${K6_CPUS:-4.0}"
START_RATE="${START_RATE:-6000}"
RECOVERY_DURATION="${RECOVERY_DURATION:-90s}"
RECOVERY_RATE="${RECOVERY_RATE:-200}"
RECOVERY_RAMP_DURATION="${RECOVERY_RAMP_DURATION:-5s}"
mkdir -p "$OUT_DIR"

VARGOD_TRACING_ENABLED=false VARGOD_LOG_LEVEL=INFO \
  docker compose up --no-build -d --no-deps --force-recreate api

for attempt in $(seq 1 60); do
  if curl --connect-timeout 2 --max-time 4 -fsS http://localhost:8080/actuator/health >/dev/null; then
    break
  fi
  sleep 2
done
curl -fsS http://localhost:8080/actuator/health >/dev/null

bash load/collect-resources.sh "$OUT_DIR" &
collector_pid=$!
docker compose logs -f --no-color api > "$OUT_DIR/api.log" 2>&1 &
logs_pid=$!
stop_collectors() {
  if [[ -n "${collector_pid:-}" ]]; then
    kill "$collector_pid" 2>/dev/null || true
    wait "$collector_pid" 2>/dev/null || true
    collector_pid=""
  fi
  if [[ -n "${logs_pid:-}" ]]; then
    kill "$logs_pid" 2>/dev/null || true
    wait "$logs_pid" 2>/dev/null || true
    logs_pid=""
  fi
}
trap stop_collectors EXIT INT TERM

set +e
K6_CPUS="$K6_CPUS" MAX_VUS="$MAX_VUS" PREALLOCATED_VUS="$PREALLOCATED_VUS" \
CAPACITY_RATES="$CAPACITY_RATES" CAPACITY_STEP="$CAPACITY_STEP" START_RATE="$START_RATE" \
RECOVERY_RATE="$RECOVERY_RATE" RECOVERY_RAMP_DURATION="$RECOVERY_RAMP_DURATION" RECOVERY_DURATION="$RECOVERY_DURATION" \
LOAD_MODE=capacity LOAD_DURATION=1s LOAD_RESULT_NAME="$RESULT_NAME" \
  docker compose --profile load run --no-deps --rm k6 run \
    --out "json=/results/$RESULT_NAME/k6-timeseries.json" \
    '--summary-trend-stats=avg,min,med,max,p(90),p(95),p(99)' \
    --summary-export="/results/$RESULT_NAME/k6-summary.json" \
    /scripts/scenarios.js 2>&1 | tee "$OUT_DIR/k6.log"
k6_status=${PIPESTATUS[0]}
set -e

stop_collectors
collector_pid=""
logs_pid=""
python3 load/summarize_resources.py "$OUT_DIR/docker-stats.csv" >/dev/null
python3 load/summarize_k6_timeseries.py \
  --k6-json "$OUT_DIR/k6-timeseries.json" \
  --resources-csv "$OUT_DIR/docker-stats.csv" \
  --output-dir "$OUT_DIR" \
  --title "LR4 overload and recovery: ${CAPACITY_RATES} RPS, then ${RECOVERY_RATE} RPS"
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
