#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
VERSION=1.23.8
JAR=".gradle/tools/detekt-cli-${VERSION}-all.jar"
mkdir -p "$(dirname "$JAR")" static-analysis
if [[ ! -s "$JAR" ]]; then
  curl -fL --retry 3 \
    "https://github.com/detekt/detekt/releases/download/v${VERSION}/detekt-cli-${VERSION}-all.jar" \
    -o "$JAR"
fi
source_list="$(rg --files -g '*.kt' | sort | paste -sd, -)"
if [[ -z "$source_list" ]]; then
  echo "No Kotlin sources found" >&2
  exit 1
fi
java -jar "$JAR" \
  --input "$source_list" \
  --config config/detekt/detekt.yml \
  --report html:static-analysis/detekt.html \
  --report xml:static-analysis/detekt.xml \
  --jvm-target 17
