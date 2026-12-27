#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
SIMULATOR_ID="${SIMULATOR_ID:-7376690B-CC9F-4668-9837-28B681A76FAB}"
cargo build --locked --manifest-path backend/Cargo.toml
if lsof -nP -iTCP:18945 -sTCP:LISTEN >/dev/null 2>&1; then
  print -u2 "Port 18945 is already in use. Stop the existing listener before running this test."
  exit 1
fi
PRONTO_BIND=127.0.0.1:18945 backend/target/debug/pronto-local-api > /tmp/pronto-ui-api-server.log 2>&1 &
SERVER_PID=$!
trap 'kill "$SERVER_PID" 2>/dev/null || true' EXIT
for attempt in {1..30}; do
  if curl -fsS http://127.0.0.1:18945/health >/dev/null 2>&1; then break; fi
  sleep 1
done
kill -0 "$SERVER_PID" 2>/dev/null || { print -u2 "Local API failed to start."; exit 1; }
python3 - <<'PY'
import json, urllib.request
from datetime import datetime, timedelta, timezone
india = timezone(timedelta(hours=5, minutes=30))
tomorrow = datetime.now(india).date() + timedelta(days=1)
payload = {"client_request_id":"ui-fixture-1","start_at":f"{tomorrow}T12:00:00+05:30","address":"Fictional test address","items":[{"service_id":1,"minutes":30,"quantity":1}]}
req = urllib.request.Request("http://127.0.0.1:18945/v1/bookings", data=json.dumps(payload).encode(), headers={"Content-Type":"application/json"}, method="POST")
with urllib.request.urlopen(req) as response:
    assert json.load(response)["booking"]["id"] == 1
PY
TEST_RUNNER_PRONTO_RUN_LOCAL_API_UI_TEST=1 xcodebuild -project ProntoClone.xcodeproj -scheme ProntoClone -configuration Debug -destination "platform=iOS Simulator,id=$SIMULATOR_ID" -derivedDataPath /tmp/ProntoCloneSimDebugDerived CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES -parallel-testing-enabled NO -only-testing:ProntoCloneUITests/ProntoCloneUITests/testLocalBackendHistoryAndCancellation test
curl -fsS http://127.0.0.1:18945/v1/bookings | python3 -c '
import json,sys
rows = json.load(sys.stdin)
assert {row["id"]: row["status"] for row in rows} == {1:"cancelled", 2:"local_pending", 3:"cancelled"}
print("Server confirmed single cancellation and independent series cancellation")
'
