#!/bin/bash
# Render checks for image.tag pinned with a digest. Needs helm, yq.
set -euo pipefail

cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

base=(--set image.tag=test --set stateExport.betterleaks.tag=test --set tailscale.tag=test)
render() { helm template .. "${base[@]}" "$@" | yq -o=json -I=0 '.'; }
fail() { echo "FAIL: $*" >&2; exit 1; }
pick() { yq -p=json -o=json "select($1)" "$2"; }

digest=sha256:0000000000000000000000000000000000000000000000000000000000000000
render --set image.repository=example/hermes --set-string "image.tag=1.2.3@$digest" >"$tmp/all.json"
pick '.kind == "Deployment"' "$tmp/all.json" >"$tmp/deploy.json"
field() { yq -p=json -o=yaml "$1" "$tmp/deploy.json"; }

[ "$(field '.spec.template.spec.containers[] | select(.name == "state-export") | .env[] | select(.name == "HERMES_IMAGE_TAG") | .value')" = 1.2.3 ] ||
  fail "HERMES_IMAGE_TAG must be the bare tag"
images=$(field '[.spec.template.spec | (.containers[], .initContainers[]) | .image | select(test("^example/hermes:"))] | unique | join(",")')
[ "$images" = "example/hermes:1.2.3@$digest" ] || fail "Hermes images must keep the digest, got: $images"

echo PASS
