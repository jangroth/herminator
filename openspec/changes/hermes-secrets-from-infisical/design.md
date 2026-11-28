# Design

## Context

See proposal.md for motivation and `specs/credential-brokering/spec.md` for the proxy requirements.

- `chart/templates/sealedsecret.yaml` renders SealedSecret `hermes-secrets` from `sealedSecret.encrypted*` values. `agent-vault-sealedsecret.yaml` renders `hermes-agent-vault` when `agentVault.encryptedHttpsProxy` is set. homekube-apps sets that value and `agentVault.caCert` in `wave-03-apps/hermes.yaml`, and tracks this repo's `HEAD`.
- Consumers: `hermes` reads `API_SERVER_KEY` and, with the block on, `HTTPS_PROXY` (`secretKeyRef`). `tailscale` reads `TS_AUTHKEY` (`secretKeyRef`). `state-export` mounts `STATE_EXPORT_SSH_KEY` as a secret volume item.
- `homekube-main` `terraform/infisical` already declares app `hermes`: project and slug `hermes`, environment `prod`, a machine identity with Kubernetes Auth for service account `infisical-auth` in namespace `hermes`, and Viewer on that project only. `terraform output identity_ids` gives the identity's ID.
- homekube-apps#169 (aperture-egress Tailscale auth key from Infisical) is the pattern this follows: SA `infisical-auth` + `system:auth-delegator` ClusterRoleBinding, an `InfisicalSecret` with `kubernetesAuth`, `autoCreateServiceAccountToken: true`, `creationPolicy: Owner`, `resyncInterval: 1m`, and CA `infisical/infisical-tls` key `ca.crt`. `secrets.infisical.com/auto-reload: "true"` sits on the Deployment's metadata.
- homekube#132 (Infisical operator doesn't recreate a deleted managed Secret): the operator skips reconciling on an ETag match even when the Secret is gone. At the Homepage cutover, pruning the SealedSecret garbage-collected the Secret the operator had just written, and it stayed gone until the operator restarted.
- `chart/tests/agent-vault-render.sh` starts by diffing the render without `agentVault` against `origin/main`, which fails on every chart change (#28 (agent-vault-render.sh fails on any chart change)).

## Goals / Non-Goals

**Goals:**
- A rotation of any of the four values is an edit in Infisical only, with no PR.
- The test suite passes on this branch without explaining away a failure.

**Non-Goals:**
- Splitting `hermes-secrets` into one Secret per consumer. The deploy key's isolation from Hermes is unchanged: `hermes` still mounts no part of it, and Hermes's service account still can't read the Secret.
- Fixing homekube#132 in the operator. This change works around it at cutover.
- Removing `agentVault.encryptedHttpsProxy` from homekube-apps. That is the follow-up.

## Decisions

**One InfisicalSecret per Secret, split by folder.** `hermes-secrets` syncs the root `/` of `hermes`/`prod` (non-recursive). `hermes-agent-vault` syncs folder `/agent-vault`. Each InfisicalSecret has one `managedKubeSecretReferences` entry, so each Secret holds only its own keys. *Alternative:* one InfisicalSecret at `/` with two references, using `template` to pick the keys for each Secret. Rejected: key selection moves into Go templates in the chart, and a typo there yields an empty key rather than a visible missing folder. *Alternative:* two Infisical projects. Rejected: Terraform has one identity per app, scoped to one project.

**Chart owns the auth objects.** `infisical-auth` ServiceAccount and ClusterRoleBinding `hermes-infisical-auth` to `system:auth-delegator` are rendered by the chart, next to the InfisicalSecrets that reference them, not in homekube-apps. No pod runs as `infisical-auth`. The operator creates and uses that SA's token, and the `hermes` SA gains nothing.

**`infisical` values block with the identity ID as a default.** `infisical.identityId` (from `terraform output identity_ids`, `hermes` key), `projectSlug: hermes`, `envSlug: prod`, `resyncInterval: 1m`, and the CA ref `infisical`/`infisical-tls`/`ca.crt`. The ID isn't a secret and describes homekube, like `vip`, so it sits in `values.yaml`. The templates `required` it, so an empty ID fails the render.

**Agent Vault keyed on `agentVault.caCert`.** The InfisicalSecret `hermes-agent-vault`, the proxy env and `checksum/agent-vault` render when `caCert` is set. Every proxied request needs the CA, so the CA alone marks the block as on. `encryptedHttpsProxy` is removed from the chart's values. homekube-apps still sets it until the follow-up, and Helm ignores the unknown key.

**Restarts.** `secrets.infisical.com/auto-reload: "true"` on the Deployment covers value changes in both Secrets. `checksum/agent-vault` becomes the sha256 of `caCert` alone, since the CA arrives through the ConfigMap, which auto-reload doesn't watch. With `Recreate`, every restart is a short outage.

**`TS_AUTHKEY` optional.** `optional: true` on its `secretKeyRef`. The sidecar starts from `hermes-tailscale-state` and reads the key only on a first join, so a missing or late `hermes-secrets` doesn't hold up the tailscale container. `API_SERVER_KEY`, `HTTPS_PROXY` and the deploy key volume stay required: Hermes without them would run with no API key, unproxied, or with no export.

**New values, not carried over.** All four are generated or issued fresh and entered in Infisical by hand, with no password-manager copy: a new `API_SERVER_KEY` (`openssl rand -hex 32`), a new Tailscale auth key, a new ed25519 deploy key on `herminator-state` (old one removed after cutover), and a new Agent Vault session for `HTTPS_PROXY`. No client other than Hermes uses `API_SERVER_KEY`.

**#28: assert the off-state, drop the whole-render diff.** `agent-vault-render.sh` checks, with `caCert` unset: no InfisicalSecret `hermes-agent-vault`, none of the four proxy env vars on any container or init container, no `checksum/agent-vault`, no `agent-vault-ca.crt` key in `hermes-config`. With it set: the InfisicalSecret is in `hermes` and syncs `/agent-vault` into `hermes-agent-vault`, the env is on `hermes` only, and the checksum changes with the CA. The `git archive` of `BASE_REF` and the "fails without `caCert`" check go. A new `chart/tests/secrets-render.sh` checks: no `SealedSecret` in any render, InfisicalSecret `hermes-secrets` syncs `/` into `hermes-secrets` with the identity and CA ref, the auth SA and binding, auto-reload on the Deployment, `TS_AUTHKEY` `optional: true`, and an empty `infisical.identityId` failing the render. *Alternative:* keep the diff with a `BASE_REF` override per branch. Rejected: it still fails by default on every chart change.

## Risks / Trade-offs

- [homekube#132: the SealedSecret prune garbage-collects `hermes-secrets` or `hermes-agent-vault` right after the operator writes it, and the operator doesn't recreate it] → README cutover step: right after the sync, check both Secrets exist and are owned by their InfisicalSecret. If not, `kubectl -n infisical-operator rollout restart deploy/infisical-controller-manager` at once. The operator stamps the pod template on its first reconcile even while the Secret is missing (seen at homekube#124 (Agent Vault's proxy token from Infisical)), and with `Recreate` the new pod sits in `CreateContainerConfigError`, so Hermes is down from the sync until that restart.
- [Merging with a value missing in Infisical → the Secret lacks a key, and Hermes doesn't start] → README: enter and check all four values before merging. Revert restores the SealedSecrets.
- [Two or more Hermes restarts at cutover (template change, then auto-reload when the Secrets sync), each a short outage of the gateway and dashboard] → accepted, Hermes is single-instance and its state is on the PVC.
- [Rotating `API_SERVER_KEY` cuts off any client still using the old one] → none exists besides Hermes itself.
- [A wrong identity ID or CA ref → InfisicalSecret not Ready and no Secret] → `kubectl apply --dry-run=server` before merge. The README Verify step checks `READY True`.

## Migration Plan

1. Before merge (human): in Infisical project `hermes`, env `prod`, enter `API_SERVER_KEY`, `TS_AUTHKEY`, `STATE_EXPORT_SSH_KEY` at `/` and `HTTPS_PROXY` at `/agent-vault`, all new. Add the new deploy key's public half to `herminator-state` with write access.
2. Merge. ArgoCD syncs `HEAD`: creates the auth objects and InfisicalSecrets, prunes both SealedSecrets.
3. Verify (README): both InfisicalSecrets `READY True`, both Secrets owned by them (else the homekube#132 workaround), pod Running, a state export succeeds, Hermes hands a task to a workspace, Hermes's identity is denied on another project.
4. Afterwards: remove the old deploy key from `herminator-state`, revoke the old Tailscale auth key and the old Agent Vault session. homekube-apps follow-up removes `encryptedHttpsProxy`.

Rollback: revert the merge. The SealedSecrets come back with the old values, as long as step 4's revocations haven't run.
