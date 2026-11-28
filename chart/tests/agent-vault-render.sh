#!/bin/bash
# Render checks for the agentVault block. Needs helm, yq.
set -euo pipefail

cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

base=(--set image.tag=test --set stateExport.betterleaks.tag=test --set tailscale.tag=test)
render() { helm template .. "${base[@]}" "$@" | yq -o=json -I=0 '.'; }
fail() { echo "FAIL: $*" >&2; exit 1; }
pick() { yq -p=json -o=json "select($1)" "$2"; }
with_env() { yq -p=json -o=yaml "[.spec.template.spec | (.containers[], .initContainers[]) | select(.env // [] | any_c(.name == \"$1\")) | .name] | join(\",\")" "$2"; }
proxy_env=(HTTPS_PROXY NO_PROXY CURL_CA_BUNDLE NODE_USE_ENV_PROXY)

# Off: no caCert.
render >"$tmp/off.json"
pick '.kind == "Deployment"' "$tmp/off.json" >"$tmp/off-deploy.json"
[ -z "$(pick '.metadata.name == "hermes-agent-vault"' "$tmp/off.json")" ] || fail "hermes-agent-vault rendered while off"
for var in "${proxy_env[@]}"; do
  [ -z "$(with_env "$var" "$tmp/off-deploy.json")" ] || fail "$var set while off"
done
[ "$(yq -p=json -o=yaml '.spec.template.metadata.annotations["checksum/agent-vault"]' "$tmp/off-deploy.json")" = null ] ||
  fail "checksum/agent-vault set while off"
[ "$(pick '.kind == "ConfigMap" and .metadata.name == "hermes-config"' "$tmp/off.json" | yq -p=json -o=yaml '.data | has("agent-vault-ca.crt")')" = false ] ||
  fail "agent-vault-ca.crt in hermes-config while off"

# On: caCert set.
on=(--set-string agentVault.caCert=ca1)
render "${on[@]}" >"$tmp/on.json"
pick '.kind == "InfisicalSecret" and .metadata.name == "hermes-agent-vault"' "$tmp/on.json" >"$tmp/is.json"
pick '.kind == "Deployment"' "$tmp/on.json" >"$tmp/deploy.json"
field() { yq -p=json -o=yaml "$1" "$tmp/is.json"; }
[ "$(field '.metadata.namespace')" = hermes ] || fail "InfisicalSecret hermes-agent-vault missing or not in hermes"
[ "$(field '.spec.authentication.kubernetesAuth.secretsScope.secretsPath')" = /agent-vault ] || fail "hermes-agent-vault must sync /agent-vault"
[ "$(field '.spec.managedKubeSecretReferences[0].secretName')" = hermes-agent-vault ] || fail "hermes-agent-vault must sync into Secret hermes-agent-vault"
for var in "${proxy_env[@]}"; do
  [ "$(with_env "$var" "$tmp/deploy.json")" = hermes ] || fail "$var must be set on the hermes container only"
done

checksum() { render "$@" | yq -p=json -o=yaml 'select(.kind == "Deployment") | .spec.template.metadata.annotations["checksum/agent-vault"]'; }
c1=$(checksum "${on[@]}")
[ "$c1" != null ] || fail "checksum/agent-vault missing"
[ "$c1" != "$(checksum --set-string agentVault.caCert=ca2)" ] || fail "checksum unchanged when the CA changes"

echo PASS
