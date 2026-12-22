#!/usr/bin/env bash
# One-command local end-to-end run:
#   1. starts the Heliolytics docker backend under its own compose project,
#   2. seeds it through the real POST /api/ingest from a strap dump,
#   3. runs the tests tagged local-backend,
#   4. stops the stack on exit and names the step that failed.
#
# Usage:
#   tool/integration.sh
#   RECORDINGS=RawData/DUMPP_2026-07 LOCAL_API_PORT=18081 tool/integration.sh
#   RECORDINGS="<dump folder>" MAC=AA:BB:CC:DD:EE:FF tool/integration.sh
#   KEEP_STACK=1 RECORDINGS="<dump folder>" tool/integration.sh
#
# KEEP_STACK=1 stops after seeding: no tests, and the stack keeps running so
# its database can be compared (ticket 145). The script prints the command
# that stops it.
#
# The dump folder must be a strap dump with manifest.json and <code>_raw.bin
# files. Never pass a Zepp export. Dumps stay git-ignored.
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

BACKEND_DIR="${HELIOLYTICS_BACKEND_DIR:-}"
if [[ -z "$BACKEND_DIR" ]]; then
  for candidate in \
    "$REPO_ROOT/../heliolytics" \
    "$HOME/Documents/Hobby_Projects/heliolytics"; do
    if [[ -f "$candidate/selfhost/compose.yaml" ]]; then
      BACKEND_DIR="$candidate"
      break
    fi
  done
fi
COMPOSE_FILE="$BACKEND_DIR/selfhost/compose.yaml"
RECORDINGS="${RECORDINGS:-$REPO_ROOT/RawData/DUMPP}"
API_PORT="${LOCAL_API_PORT:-18080}"
PROJECT="heliolytics-local-$$"
STEP="start"
STACK_UP=0

compose() {
  docker compose \
    --project-name "$PROJECT" \
    --file "$COMPOSE_FILE" \
    "$@"
}

cleanup() {
  local code=$?
  if (( code != 0 )); then
    echo "✗ integration failed at step: $STEP" >&2
    if (( STACK_UP )); then
      echo "── api logs (last 30 lines) ──" >&2
      compose logs --tail 30 api 2>/dev/null || true
    fi
  fi
  if (( STACK_UP )) && [[ "${KEEP_STACK:-}" == 1 && $code -eq 0 ]]; then
    echo "Stack kept: database container ${PROJECT}-db-1, API port $API_PORT."
    echo "Stop it with: docker compose --project-name $PROJECT down --volumes"
  elif (( STACK_UP )); then
    echo "Stopping compose project $PROJECT …"
    compose down --volumes --remove-orphans >/dev/null 2>&1 || true
  fi
  exit "$code"
}
trap cleanup EXIT
step() {
  STEP="$1"
  echo "── $STEP"
}

step "checking docker and inputs"
docker info >/dev/null 2>&1 || {
  echo "✗ Docker is not running. Start Docker Desktop and retry." >&2
  exit 1
}
command -v fvm >/dev/null 2>&1 || {
  echo "✗ fvm is not on PATH." >&2
  exit 1
}
[[ -n "$BACKEND_DIR" && -f "$COMPOSE_FILE" ]] || {
  echo "✗ Backend compose file not found. Set HELIOLYTICS_BACKEND_DIR." >&2
  exit 1
}
[[ -f "$RECORDINGS/manifest.json" ]] || {
  echo "✗ No strap dump at $RECORDINGS (manifest.json missing)." >&2
  exit 1
}
[[ -n "$(find "$RECORDINGS" -maxdepth 1 -name '*_raw.bin' -print -quit)" ]] || {
  echo "✗ No *_raw.bin files in $RECORDINGS." >&2
  exit 1
}

# Local-only passwords, generated per run.
export POSTGRES_PASSWORD="$(openssl rand -hex 32)"
export APP_DB_PASSWORD="$(openssl rand -hex 32)"
OWNER_PASSWORD="$(openssl rand -hex 16)"
export API_PORT
export HELIOLYTICS_IMAGE="heliolytics-local-api"

step "building the backend image"
docker build --quiet --tag "$HELIOLYTICS_IMAGE:0.0.0-dev" "$BACKEND_DIR" >/dev/null

step "starting backend (project $PROJECT, port $API_PORT)"
STACK_UP=1
compose up --detach --wait --wait-timeout 420 db api
printf '%s' "$OWNER_PASSWORD" | compose run --rm -T --no-deps migrate set-password

step "waiting for /health"
for _ in $(seq 1 30); do
  if curl -fsS "http://127.0.0.1:$API_PORT/health" >/dev/null 2>&1; then
    break
  fi
  sleep 1
done
curl -fsS "http://127.0.0.1:$API_PORT/health" >/dev/null || {
  echo "✗ Backend health check did not come back." >&2
  exit 1
}

step "signing in"
TOKEN="$(curl -fsS "http://127.0.0.1:$API_PORT/api/auth/login" \
  --header 'Content-Type: application/json' \
  --data "{\"password\":\"$OWNER_PASSWORD\",\"deviceName\":\"integration\",\"client\":\"app\"}" |
  sed -n 's/.*"token":"\([^"]*\)".*/\1/p')"
[[ -n "$TOKEN" ]] || {
  echo "✗ Sign-in returned no token." >&2
  exit 1
}

step "seeding from ${RECORDINGS#"$REPO_ROOT/"}"
SEED_ARGS=(
  --url "http://127.0.0.1:$API_PORT"
  --token "$TOKEN"
  --recordings "$RECORDINGS"
)
if [[ -n "${MAC:-}" ]]; then
  SEED_ARGS+=(--mac "$MAC")
fi
SEED_OUTPUT="$(fvm dart run tool/seed_local_backend.dart "${SEED_ARGS[@]}")"
printf '%s\n' "$SEED_OUTPUT"
SEED_FROM="$(sed -n 's/^seed-from=//p' <<<"$SEED_OUTPUT" | tail -n 1)"
SEED_TO="$(sed -n 's/^seed-to=//p' <<<"$SEED_OUTPUT" | tail -n 1)"
if [[ -z "$SEED_FROM" || -z "$SEED_TO" ]]; then
  echo "✗ Seeding did not report the covered day window." >&2
  exit 1
fi

if [[ "${KEEP_STACK:-}" == 1 ]]; then
  echo "✓ seeded days $SEED_FROM..$SEED_TO; tests skipped (KEEP_STACK=1)"
  exit 0
fi

step "running tests tagged local-backend"
fvm flutter test --run-skipped --tags local-backend \
  --dart-define="HELIOLYTICS_TEST_API_URL=http://127.0.0.1:$API_PORT" \
  --dart-define="HELIOLYTICS_TEST_TOKEN=$TOKEN" \
  --dart-define="HELIOLYTICS_TEST_SEED_FROM=$SEED_FROM" \
  --dart-define="HELIOLYTICS_TEST_SEED_TO=$SEED_TO" \
  test/integration

echo "✓ local backend run passed for seeded days $SEED_FROM..$SEED_TO"
