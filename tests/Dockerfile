FROM eclipse-temurin:17-jdk
WORKDIR /workspace
RUN apt-get update && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*
COPY . .
RUN chmod +x gradlew tests/run-tests.sh tests/run-bdd.sh
CMD ["./tests/run-tests.sh"]
