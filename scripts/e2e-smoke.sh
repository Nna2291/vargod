#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${VARGOD_BASE_URL:-http://localhost:8080}"
RUN_ID="$(date +%s)-$$"
EMAIL="e2e-${RUN_ID}@example.test"
PASSWORD="${E2E_PASSWORD:-e2e-test-password-123}"
TMP_DIR="$(mktemp -d)"
cleanup() {
  if command -v psql >/dev/null 2>&1 && [ -n "${E2E_DB_HOST:-}" ]; then
    PGPASSWORD="${E2E_DB_PASSWORD:-vargod}" psql -h "$E2E_DB_HOST" -U "${E2E_DB_USER:-vargod}" -d "${E2E_DB_NAME:-vargod}" \
      -v ON_ERROR_STOP=1 -q -c "DELETE FROM users WHERE LOWER(email) = LOWER('$EMAIL')" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

request() {
  local label="$1" method="$2" path="$3" data="${4:-}" token="${5:-}" code
  if [ -n "$data" ] && [ -n "$token" ]; then
    code="$(curl -sS -o "$TMP_DIR/body" -w '%{http_code}' -X "$method" "$BASE_URL$path" -H 'Content-Type: application/json' -H "Authorization: Bearer $token" -d "$data")"
  elif [ -n "$data" ]; then
    code="$(curl -sS -o "$TMP_DIR/body" -w '%{http_code}' -X "$method" "$BASE_URL$path" -H 'Content-Type: application/json' -d "$data")"
  elif [ -n "$token" ]; then
    code="$(curl -sS -o "$TMP_DIR/body" -w '%{http_code}' -X "$method" "$BASE_URL$path" -H "Authorization: Bearer $token")"
  else
    code="$(curl -sS -o "$TMP_DIR/body" -w '%{http_code}' -X "$method" "$BASE_URL$path")"
  fi
  safe_body="$(python3 -c 'import json,sys; d=json.load(sys.stdin) if sys.stdin.isatty() else json.load(sys.stdin); d.pop("token", None); print(json.dumps(d, separators=(",", ":")))' < "$TMP_DIR/body" 2>/dev/null || cat "$TMP_DIR/body")"
  printf '%s status=%s body=%s\n' "$label" "$code" "$safe_body" >&2
  printf '%s' "$code"
}

echo 'E2E demo: register -> login -> /me -> protected endpoint -> rejected invalid login'
code="$(request register POST /api/auth/register "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")"
[ "$code" = 201 ] || { echo 'FAIL register'; exit 1; }
code="$(request login POST /api/auth/login "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")"
[ "$code" = 200 ] || { echo 'FAIL login'; exit 1; }
TOKEN="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["token"])' < "$TMP_DIR/body")"
code="$(request me GET /api/auth/me '' "$TOKEN")"
[ "$code" = 200 ] || { echo 'FAIL /me'; exit 1; }
code="$(request protected GET '/api/experiments?scope=mine' '' "$TOKEN")"
[ "$code" = 200 ] || { echo 'FAIL protected request'; exit 1; }
code="$(request expected-invalid-login POST /api/auth/login "{\"email\":\"$EMAIL\",\"password\":\"incorrect-password\"}")"
[ "$code" = 401 ] || { echo 'FAIL invalid credentials must return 401'; exit 1; }
echo 'PASS E2E smoke'
