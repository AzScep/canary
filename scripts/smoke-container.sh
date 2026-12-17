#!/usr/bin/env bash
# Runs the smoke check the way a deploy does: inside the running container, under the limits of
# apps/canary/compose.yml in AzScep/deployment-script.
#   scripts/smoke-container.sh <image> [--without-config]
# --without-config starts the canary with neither its setting nor its secret, and exits 0 only
# when the canary was reachable and the smoke failed both config checks, proving it catches a
# missing config rather than an app that never started.
set -euo pipefail

image=${1:?usage: scripts/smoke-container.sh <image> [--without-config]}
mode=${2:-}
if [[ -n "$mode" && "$mode" != --without-config ]]; then
  echo "unknown option: $mode" >&2
  exit 2
fi

app="canary-smoke-$$-$RANDOM"
output=$(mktemp)
trap 'rm -f "$output"; docker rm --force "$app" >/dev/null 2>&1 || true' EXIT

config=(--env CANARY_GREETING='Hello from the canary smoke run' --env CANARY_SECRET='ci-only-not-a-real-secret')
if [[ "$mode" == --without-config ]]; then
  config=()
fi

docker run --detach --name "$app" --network none --memory 128m \
  --read-only --cap-drop ALL --security-opt no-new-privileges \
  ${config[@]+"${config[@]}"} "$image" >/dev/null

set +e
docker exec "$app" env SMOKE_ENVIRONMENT=ci SMOKE_BASE_URL=http://127.0.0.1:8080 node smoke/smoke.mjs | tee "$output"
status=${PIPESTATUS[0]}
set -e

if [[ "$mode" == --without-config ]]; then
  if [[ $status -eq 1 ]] && grep -qx 'ok reachable' "$output" \
    && grep -q '^FAIL setting delivered:' "$output" && grep -q '^FAIL secret delivered:' "$output"; then
    echo 'the smoke failed both config checks without config, as it must'
    exit 0
  fi
  echo "the smoke exited $status without config; it must reach the canary and fail both config checks" >&2
  docker logs "$app" >&2 || true
  exit 1
fi
if [[ $status -ne 0 ]]; then
  docker logs "$app" >&2 || true
fi
exit "$status"
