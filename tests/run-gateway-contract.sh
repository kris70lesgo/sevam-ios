#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
test_dir="$(mktemp -d)"
trap 'rm -f "$test_dir/gateway-contract"; rmdir "$test_dir"' EXIT
swiftc -swift-version 5 -D DEBUG Pronto/ProntoLocalAPI.swift Pronto/SevamGateway.swift \
    tests/gateway/SevamGatewayContract.swift -o "$test_dir/gateway-contract"
"$test_dir/gateway-contract"
