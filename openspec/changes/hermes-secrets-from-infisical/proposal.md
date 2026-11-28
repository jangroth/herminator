# Proposal

Source issue: [homekube#126 (Hermes's secrets from Infisical)](https://github.com/jangroth/homekube/issues/126), under homekube#114 (Deploy the Infisical operator so secrets sync from Infisical). Also fixes [#28 (agent-vault-render.sh fails on any chart change)](https://github.com/jangroth/herminator/issues/28).

## Why

Hermes's credentials live in git as SealedSecret ciphertext, so rotating one means a `kubeseal` run, a values edit and a commit, and the ciphertext stays in git history for good. homekube now runs the Infisical operator, and Terraform in `homekube-main` already declares the Infisical project `hermes`, its `prod` environment and a machine identity bound to service account `infisical-auth` in namespace `hermes`. Moving both Secrets onto it takes the last sealed secret out of `herminator` and makes a rotation a value change in Infisical.

## What Changes

- Both SealedSecrets become `InfisicalSecret`s that sync from project `hermes`, environment `prod`. The synced Secrets keep their names, so nothing that reads them changes:
  - `hermes-secrets`: `API_SERVER_KEY`, `TS_AUTHKEY`, `STATE_EXPORT_SSH_KEY`.
  - `hermes-agent-vault`: `HTTPS_PROXY`.
- The chart adds service account `infisical-auth` in `hermes`, bound to `system:auth-delegator`, for Infisical Kubernetes Auth. The `InfisicalSecret`s trust Infisical through the CA in `infisical/infisical-tls`.
- **BREAKING (values)**: `sealedSecret.*` and `agentVault.encryptedHttpsProxy` are removed. The Agent Vault block now switches on when `agentVault.caCert` is set. A leftover `encryptedHttpsProxy` in homekube-apps is ignored until its follow-up removes it.
- A value change in Infisical restarts Hermes through `secrets.infisical.com/auto-reload` on the Deployment. `checksum/agent-vault` now covers the proxy CA only.
- `TS_AUTHKEY` becomes optional on the `tailscale` container, since only a first join reads it (as in homekube-apps#169 (aperture-egress Tailscale auth key from Infisical)).
- All four values are new: the sealed ones are not carried over.
- `chart/tests/agent-vault-render.sh` checks what "Agent Vault off" guarantees instead of diffing the whole render against `origin/main`.
- No client other than Hermes uses `API_SERVER_KEY`, so a new value needs no change elsewhere.

## Capabilities

### New Capabilities

None.

### Modified Capabilities
- `credential-brokering`: the block is keyed on the proxy CA rather than ciphertext; the proxy URL reaches the pod from Infisical, not as a sealed secret; a rotation in Infisical restarts Hermes. The "identical to the previous chart version" scenario becomes a list of objects and settings absent while off.

`state-export` names the `hermes-secrets` Secret but not sealed-secrets, and its requirements hold unchanged, so it has no delta.

## Impact

- `chart/templates/`: `sealedsecret.yaml` and `agent-vault-sealedsecret.yaml` replaced by InfisicalSecret templates; new `infisical-auth` ServiceAccount and ClusterRoleBinding; `deployment.yaml` (auto-reload, checksum, `optional: true`, gating on `caCert`).
- `chart/values.yaml` (new `infisical` block, removed ciphertext values), `chart/Chart.yaml` version, `chart/tests/`.
- `README.md` (human steps: values in Infisical, cutover, verify), `CHANGELOG.md`.
- Live system: the cutover is the merge, because homekube-apps tracks `HEAD`. Values must be in Infisical first. Hermes restarts at least once.
- homekube-apps follow-up: remove `agentVault.encryptedHttpsProxy` from `wave-03-apps/hermes.yaml`, logged in this repo's `CHANGELOG.md` (homekube's changelog is archived; its record is the merged PR).
