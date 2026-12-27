#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
SIMULATOR_ID="${SIMULATOR_ID:-7376690B-CC9F-4668-9837-28B681A76FAB}"
if lsof -nP -iTCP:18946 -sTCP:LISTEN >/dev/null 2>&1; then
  print -u2 "Port 18946 is already in use."
  exit 1
fi
cargo build --locked --manifest-path backend/Cargo.toml
PRONTO_BIND=127.0.0.1:18946 backend/target/debug/pronto-local-api >/tmp/pronto-cart-api.log 2>&1 &
SERVER_PID=$!
trap 'kill "$SERVER_PID" 2>/dev/null || true' EXIT
for attempt in {1..30}; do
  if curl -fsS http://127.0.0.1:18946/health >/dev/null 2>&1; then break; fi
  sleep 1
done
kill -0 "$SERVER_PID"
TEST_RUNNER_PRONTO_RUN_CART_BACKEND_TEST=1 xcodebuild -project ProntoClone.xcodeproj -scheme ProntoClone -configuration Debug -destination "platform=iOS Simulator,id=$SIMULATOR_ID" -derivedDataPath /tmp/ProntoCloneSimDebugDerived CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES -parallel-testing-enabled NO -only-testing:ProntoCloneUITests/ProntoCloneUITests/testCartCheckoutUsesLocalBackend test
curl -fsS http://127.0.0.1:18946/v1/bookings | python3 -c '
import json, sys
rows = json.load(sys.stdin)
assert len(rows) == 1 and rows[0]["status"] == "cancelled", rows
assert rows[0]["items"][0]["service_id"] == 1, rows
print("Local checkout and cancellation verified on the Rust server.")
'
