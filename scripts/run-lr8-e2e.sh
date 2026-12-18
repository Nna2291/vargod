#!/usr/bin/env bash
set -Eeuo pipefail

export E2E_PASSWORD="${E2E_PASSWORD:-lr8-$(date +%s)-$RANDOM-A9!}"
restore_mock_mode() {
  VARGOD_GEOLOCATION_BASE_URL=http://geolocation-mock:8080 \
    docker compose up --no-build -d --no-deps --force-recreate api >/dev/null 2>&1 || true
}
trap restore_mock_mode EXIT

bash scripts/build-local-api-image.sh
VARGOD_GEOLOCATION_BASE_URL=http://geolocation-mock:8080 \
  docker compose up --no-build -d db geolocation-mock api

wait_for_api() {
  for attempt in $(seq 1 60); do
    if curl --connect-timeout 2 --max-time 4 -fsS http://localhost:8080/actuator/health >/dev/null; then
      return 0
    fi
    sleep 2
  done
  docker compose logs --tail=100 api geolocation-mock
  return 1
}

wait_for_api
docker compose --profile test run --build --rm \
  -e 'CUCUMBER_TAGS=@e2e and @lr8-mock' bdd-runner

VARGOD_GEOLOCATION_BASE_URL=https://ipwho.is \
  docker compose up --no-build -d --no-deps --force-recreate api
wait_for_api
docker compose --profile test run --rm \
  -e 'CUCUMBER_TAGS=@e2e and @lr8-real' bdd-runner

echo "LR8 mock and real-provider BDD scenarios passed. API will be returned to mock mode."
