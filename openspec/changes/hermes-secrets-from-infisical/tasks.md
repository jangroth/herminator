# Tasks

## 1. Render tests (#28 (agent-vault-render.sh fails on any chart change))

- [ ] 1.1 Rewrite `chart/tests/agent-vault-render.sh` per design (off-state assertions with `caCert` unset; on-state: InfisicalSecret `hermes-agent-vault` in `hermes` syncing `/agent-vault`, proxy env on `hermes` only, checksum changes with the CA). Drop the `git archive` of `BASE_REF` and the "fails without `caCert`" check. Verify it fails against today's templates (no InfisicalSecret yet) and that a guard broken on purpose, e.g. `NO_PROXY` rendered unconditionally, fails the off checks.
- [ ] 1.2 Add `chart/tests/secrets-render.sh`: no `SealedSecret` rendered with or without `caCert`; InfisicalSecret `hermes-secrets` syncs `/` of `hermes`/`prod` into Secret `hermes-secrets` with `creationPolicy: Owner`, the identity ID, SA `infisical-auth` and CA `infisical/infisical-tls` `ca.crt`; SA `infisical-auth` and ClusterRoleBinding to `system:auth-delegator`; `secrets.infisical.com/auto-reload: "true"` on the Deployment metadata; `TS_AUTHKEY` `optional: true`; render fails with `--set infisical.identityId=`. Verify it fails against today's templates.

## 2. Chart

- [ ] 2.1 Get the `hermes` value of `terraform output identity_ids` in `homekube-main` `terraform/infisical` (ask the user if Terraform state isn't reachable from here). Add the `infisical` values block (`identityId`, `projectSlug: hermes`, `envSlug: prod`, `resyncInterval: 1m`, CA ref) and remove `sealedSecret.*` and `agentVault.encryptedHttpsProxy`, updating the `agentVault` comments. Verify `helm lint` passes.
- [ ] 2.2 Replace `templates/sealedsecret.yaml` with an InfisicalSecret template for `hermes-secrets`, and `agent-vault-sealedsecret.yaml` with one for `hermes-agent-vault` rendered only when `agentVault.caCert` is set. Add `templates/infisical-auth.yaml` (SA + ClusterRoleBinding `hermes-infisical-auth`). Verify `secrets-render.sh` and the InfisicalSecret checks in `agent-vault-render.sh` pass.
- [ ] 2.3 In `deployment.yaml`: add `secrets.infisical.com/auto-reload: "true"` to the Deployment metadata, gate the proxy env and annotation on `caCert`, make `checksum/agent-vault` the sha256 of `caCert` alone, and set `optional: true` on `TS_AUTHKEY`. Verify both render tests pass and `helm template` with homekube-apps' current `hermes.yaml` values (including the leftover `encryptedHttpsProxy`) renders the Agent Vault block on.
- [ ] 2.4 Verify against the cluster: `helm template` with homekube-apps' values piped to `kubectl apply --dry-run=server -f -` succeeds for every resource, including both InfisicalSecrets.
- [ ] 2.5 Bump `chart/Chart.yaml` version, add a `CHANGELOG.md` entry linking this change, homekube#126 (Hermes's secrets from Infisical) and #28 (agent-vault-render.sh fails on any chart change), and update `README.md`: the Status paragraph's secret source, a "Secrets in Infisical (human step)" section (the four values, folders `/` and `/agent-vault`, generating each new value, no password-manager copy), a one-time "Cutover from sealed secrets" section including the homekube#132 (deleted Secret not recreated) workaround, and a "Verify" section. Verify `openspec validate hermes-secrets-from-infisical --strict` passes.

## 3. Cutover (human, with the agent checking)

- [ ] 3.1 The user enters the four new values in Infisical and adds the new deploy key to `herminator-state`. Verify with `infisical export` or the UI that `/` holds exactly `API_SERVER_KEY`, `TS_AUTHKEY`, `STATE_EXPORT_SSH_KEY` and `/agent-vault` holds `HTTPS_PROXY`.
- [ ] 3.2 After merge, verify: both InfisicalSecrets `READY True`; Secrets `hermes-secrets` and `hermes-agent-vault` exist and are owned by them (else apply the homekube#132 workaround); the pod is Running with all containers ready; a state export succeeds; Hermes hands a task to a workspace; `curl` from `hermes` through the proxy shows issuer `CN=Infisical Agent Vault Proxy`; Hermes's identity is denied when it targets another project.
- [ ] 3.3 Remove the old deploy key from `herminator-state` and revoke the old Tailscale auth key and Agent Vault session. Verify the next state export still succeeds.

## Workflow follow-up

- homekube-apps PR removing `agentVault.encryptedHttpsProxy` from `wave-03-apps/hermes.yaml`, with an entry in this repo's `CHANGELOG.md` (homekube's changelog is archived and read-only; its record is the merged PR).
- Archive the change once verified. The archive PR closes homekube#126 (Hermes's secrets from Infisical) and #28 (agent-vault-render.sh fails on any chart change).
