FROM alpine:3.20
RUN apk add --no-cache bash curl python3 postgresql-client
WORKDIR /workspace
COPY scripts/e2e-smoke.sh /workspace/e2e-smoke.sh
RUN chmod +x /workspace/e2e-smoke.sh
ENTRYPOINT ["/workspace/e2e-smoke.sh"]
