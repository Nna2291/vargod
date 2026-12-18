#!/usr/bin/env bash
set +e
target="${VARGOD_BASE_URL:-http://localhost:8080}"
if ! curl --connect-timeout 2 --max-time 4 -fsS "$target/api/models" >/dev/null; then
  echo "E2E target is unavailable: $target/api/models"
  mkdir -p /workspace/test-artifacts
  echo "E2E target is unavailable: $target/api/models" > /workspace/test-artifacts/bdd-target-unavailable.txt
  exit 1
fi
./gradlew --no-daemon :api:test
status=$?
mkdir -p /workspace/test-artifacts
[ ! -d api/build/reports/tests/test ] || cp -R api/build/reports/tests/test /workspace/test-artifacts/bdd-tests
[ ! -d api/build/test-results/test ] || cp -R api/build/test-results/test /workspace/test-artifacts/bdd-results
exit "$status"
