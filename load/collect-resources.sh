#!/usr/bin/env bash
set -euo pipefail
OUT="${1:-load-results}"
mkdir -p "$OUT"
CSV="$OUT/docker-stats.csv"
printf 'time,container,cpu_pct,memory_usage,memory_limit,memory_pct,block_io\n' > "$CSV"
while :; do
  timestamp="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  docker stats --no-stream --format '{{.Name}},{{.CPUPerc}},{{.MemUsage}},{{.MemPerc}},{{.BlockIO}}' \
    | while IFS=, read -r container cpu memory mem_pct block_io; do
        usage="${memory% / *}"; limit="${memory#* / }"
        printf '%s,%s,%s,%s,%s,%s,%s\n' "$timestamp" "$container" "$cpu" "$usage" "$limit" "$mem_pct" "$block_io"
      done >> "$CSV"
  sleep 1
done
