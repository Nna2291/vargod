#!/usr/bin/env bash
set -Eeuo pipefail

OUT_DIR="${OUT_DIR:-load-results/lr6}"
DURATION="${DURATION:-2m}"
RATE="${RATE:-50}"
mkdir -p "$OUT_DIR"
collector_pid=""
result=0

stop_collector() {
  if [[ -n "$collector_pid" ]]; then
    kill "$collector_pid" 2>/dev/null || true
    wait "$collector_pid" 2>/dev/null || true
    collector_pid=""
  fi
}
trap stop_collector EXIT INT TERM

bash scripts/build-local-api-image.sh
docker compose --profile observability up --no-build -d db geolocation-mock jaeger

wait_for_api() {
  for attempt in $(seq 1 60); do
    if curl --connect-timeout 2 --max-time 4 -fsS http://localhost:8080/actuator/health >/dev/null; then
      return 0
    fi
    sleep 2
  done
  docker compose logs --tail=100 api
  return 1
}

run_scenario() {
  local name="$1"
  local tracing="$2"
  local log_level="$3"
  echo "=== LR6: $name (tracing=$tracing, log=$log_level, rate=${RATE} req/s, duration=${DURATION}) ==="

  VARGOD_TRACING_ENABLED="$tracing" \
    VARGOD_LOG_LEVEL="$log_level" \
    VARGOD_TRACING_SAMPLE_PROBABILITY=1.0 \
    OTEL_EXPORTER_OTLP_ENDPOINT=http://jaeger:4318/v1/traces \
    docker compose up --no-build -d --no-deps --force-recreate api
  wait_for_api

  local scenario_dir="$OUT_DIR/$name"
  mkdir -p "$scenario_dir"
  bash load/collect-resources.sh "$scenario_dir" &
  collector_pid=$!
  sleep 2

  set +e
  LOAD_MODE=fixed \
    LOAD_RATE="$RATE" \
    LOAD_DURATION="$DURATION" \
    LOAD_RESULT_NAME="lr6/$name" \
    docker compose --profile load run --no-deps --rm k6
  local k6_status=$?
  set -e

  stop_collector
  python3 load/summarize_resources.py "$scenario_dir/docker-stats.csv" > "$scenario_dir/resource-summary.txt"
  if [[ $k6_status -ne 0 ]]; then
    echo "k6 reported a threshold failure for $name (status $k6_status); artifacts were kept." >&2
    result=1
  fi
}

run_scenario baseline false INFO
run_scenario tracing true INFO
run_scenario verbose-logging false DEBUG
python3 scripts/summarize-lr6.py --input "$OUT_DIR" --output "$OUT_DIR"

echo "LR6 artifacts: $OUT_DIR"
exit "$result"
