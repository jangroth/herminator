#!/bin/bash
# Render checks for the Infisical-sourced Secrets. Needs helm, yq.
set -euo pipefail

cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

base=(--set image.tag=test --set stateExport.betterleaks.tag=test --set tailscale.tag=test)
render() { helm template .. "${base[@]}" "$@" | yq -o=json -I=0 '.'; }
fail() { echo "FAIL: $*" >&2; exit 1; }
pick() { yq -p=json -o=json "select($1)" "$tmp/all.json"; }

for extra in "" "--set-string agentVault.caCert=ca1"; do
  # shellcheck disable=SC2086
  [ -z "$(render $extra | yq -p=json -o=json 'select(.kind == "SealedSecret")')" ] || fail "SealedSecret rendered ($extra)"
done

render >"$tmp/all.json"
pick '.kind == "InfisicalSecret" and .metadata.name == "hermes-secrets"' >"$tmp/is.json"
field() { yq -p=json -o=yaml "$1" "$tmp/is.json"; }
[ "$(field '.metadata.namespace')" = hermes ] || fail "InfisicalSecret hermes-secrets missing or not in hermes"
auth=.spec.authentication.kubernetesAuth
[ "$(field "$auth.identityId")" = "$(yq .infisical.identityId ../values.yaml)" ] || fail "identityId must come from infisical.identityId"
[ "$(field "$auth.serviceAccountRef.name")/$(field "$auth.serviceAccountRef.namespace")" = infisical-auth/hermes ] || fail "auth SA must be hermes/infisical-auth"
[ "$(field "$auth.secretsScope.projectSlug")/$(field "$auth.secretsScope.envSlug")$(field "$auth.secretsScope.secretsPath")" = hermes/prod/ ] ||
  fail "hermes-secrets must sync hermes/prod at /"
[ "$(field '.spec.managedKubeSecretReferences[0] | .secretName + " " + .creationPolicy')" = "hermes-secrets Owner" ] ||
  fail "hermes-secrets must own Secret hermes-secrets"
[ "$(field '.spec.tls.caRef | .secretNamespace + "/" + .secretName + ":" + .key')" = infisical/infisical-tls:ca.crt ] || fail "CA ref must be infisical/infisical-tls ca.crt"

[ "$(pick '.kind == "ServiceAccount" and .metadata.name == "infisical-auth"' | yq -p=json -o=yaml '.metadata.namespace')" = hermes ] ||
  fail "ServiceAccount infisical-auth missing in hermes"
crb=$(pick '.kind == "ClusterRoleBinding" and .metadata.name == "hermes-infisical-auth"')
[ "$(echo "$crb" | yq -p=json -o=yaml '.roleRef.name + " " + (.subjects[0] | .namespace + "/" + .name)')" = "system:auth-delegator hermes/infisical-auth" ] ||
  fail "ClusterRoleBinding hermes-infisical-auth must bind hermes/infisical-auth to system:auth-delegator"

pick '.kind == "Deployment"' >"$tmp/deploy.json"
[ "$(yq -p=json -o=yaml '.metadata.annotations["secrets.infisical.com/auto-reload"]' "$tmp/deploy.json")" = true ] ||
  fail "auto-reload missing on the Deployment"
[ "$(yq -p=json -o=yaml '.spec.template.spec.containers[] | select(.name == "tailscale") | .env[] | select(.name == "TS_AUTHKEY") | .valueFrom.secretKeyRef.optional' "$tmp/deploy.json")" = true ] ||
  fail "TS_AUTHKEY must be optional"

! helm template .. "${base[@]}" --set infisical.identityId= >/dev/null 2>&1 || fail "render must fail without infisical.identityId"

echo PASS
