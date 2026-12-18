#!/usr/bin/env bash
set -Eeuo pipefail

cleanup() {
  status=$?
  trap - EXIT INT TERM
  docker compose --profile test rm --stop --force test-db >/dev/null 2>&1 || true
  exit "$status"
}
trap cleanup EXIT INT TERM

# Каждый запуск получает чистый одноразовый PostgreSQL без volume.
docker compose --profile test up --detach --force-recreate test-db
docker compose --profile test run --build --rm test-runner
