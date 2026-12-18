#!/usr/bin/env bash
set -Eeuo pipefail

# Build the Spring Boot jar with the host Gradle cache, then assemble its small
# runtime image. The production Dockerfile remains a self-contained build.
if [[ -x /usr/libexec/java_home ]]; then
  jdk17="$(/usr/libexec/java_home -v 17)"
  export JAVA_HOME="$jdk17"
  export PATH="$JAVA_HOME/bin:$PATH"
fi

./gradlew --no-daemon :api:bootJar -x test
docker build -f api/Dockerfile.runtime -t vargod-api:local api
