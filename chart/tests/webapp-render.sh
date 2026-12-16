#!/bin/bash
# Render checks for the gateway-served Webapp. Needs helm, yq.
set -euo pipefail

cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

base=(--set image.tag=test --set stateExport.betterleaks.tag=test --set tailscale.tag=test)
render() { helm template .. "${base[@]}" "$@" | yq -o=json -I=0 '.'; }
fail() { echo "FAIL: $*" >&2; exit 1; }
pick() { yq -p=json -o=json "select($1)" "$2"; }

render --set dashboard.publicUrl=https://hermes.example >"$tmp/all.json"
pick '.kind == "Deployment"' "$tmp/all.json" >"$tmp/deploy.json"
pick '.kind == "ConfigMap" and .metadata.name == "hermes-config"' "$tmp/all.json" >"$tmp/cm.json"
yq -p=json -o=yaml '.data["config.yaml"]' "$tmp/cm.json" >"$tmp/config.yaml"
seed() { yq "$1" "$tmp/config.yaml"; }

dash_env=$(yq -p=json -o=yaml '[.spec.template.spec | (.containers[], .initContainers[]) | .env // [] | .[] | select(.name | test("^HERMES_DASHBOARD")) | .name] | join(",")' "$tmp/deploy.json")
[ -z "$dash_env" ] || fail "the standalone dashboard is still started: $dash_env"

[ "$(seed '.webapp.enabled')" = true ] || fail "webapp.enabled must be true"
[ "$(seed '.webapp.host')" = 0.0.0.0 ] || fail "webapp.host must be 0.0.0.0, a loopback bind switches the sign-in gate off"
[ "$(seed '.webapp.public_url')" = https://hermes.example ] || fail "webapp.public_url must follow dashboard.publicUrl"
proxied=$(yq -p=json -o=yaml '.data["nginx.conf"]' "$tmp/cm.json" | sed -n 's|.*proxy_pass http://127.0.0.1:\([0-9]*\);.*|\1|p')
[ "$(seed '.webapp.port')" = "$proxied" ] || fail "webapp.port must be the port nginx proxies to ($proxied)"
[ "$(seed '.dashboard.oauth.provider')" = self-hosted ] || fail "the Dex sign-in must stay configured"

echo PASS
