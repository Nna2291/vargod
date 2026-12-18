#!/usr/bin/env bash
set +e
./gradlew --no-daemon test
status=$?
mkdir -p /workspace/test-artifacts
for module in domain business-logic data-access api; do
  [ ! -d "$module/build/reports/tests/test" ] || cp -R "$module/build/reports/tests/test" "/workspace/test-artifacts/${module}-tests"
  [ ! -d "$module/build/test-results/test" ] || cp -R "$module/build/test-results/test" "/workspace/test-artifacts/${module}-results"
done
exit "$status"
