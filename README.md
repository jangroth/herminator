# herminator

Packaging and deploying [Hermes Agent](https://hermes-agent.nousresearch.com/) (Nous Research) onto the homekube Raspberry Pi k8s cluster.

## Status

Deployed to homekube via ArgoCD. Image versions are pinned in `homekube-apps` and bumped by Renovate ([ADR-0007 (image pins in homekube-apps)](docs/adr/0007-image-pins-in-homekube-apps.md)). Hermes' readable runtime state is exported hourly to the private repo [`jangroth/herminator-state`](https://github.com/jangroth/herminator-state), whose README lists what is [exported, ignored and unclassified](https://github.com/jangroth/herminator-state#exported), and an alert goes to Telegram if no export has succeeded for 12 hours. With `agentVault.caCert` set, Hermes's outbound HTTPS goes through homekube's Infisical Agent Vault proxy, which attaches the real API credentials, so the pod holds only a revocable session token ([homekube spec 010](https://github.com/jangroth/homekube/blob/main/docs/archive/specs/010-agent-vault-hermes.md)). Hermes's secrets come from Infisical, synced by the Infisical operator ([homekube ADR-0011 (Infisical is the secret store)](https://github.com/jangroth/homekube/blob/main/docs/adr/0011-infisical-secret-store.md)).

## Secrets in Infisical (human step)

Infisical project `hermes`, environment `prod` (UI: `https://192.168.86.247`), holds Hermes's four values. The project and its machine identity come from `homekube-main`'s `terraform/infisical/`. If Infisical was rebuilt empty rather than restored, set `infisical.identityId` in `chart/values.yaml` to `hermes` from its `terraform output identity_ids`. Each value lives only in Infisical, covered by its backup; none goes in the password manager.

| Path | Key | Synced into | New value |
|------|-----|-------------|-----------|
| `/` | `API_SERVER_KEY` | `hermes-secrets` | `openssl rand -hex 32 \| pbcopy`. Only Hermes uses it. |
| `/` | `TS_AUTHKEY` | `hermes-secrets` | Tailscale admin console → Settings → Keys → Generate auth key: **reusable**, **not ephemeral**, pre-approved, **Tags** on with `tag:hermes`, 90 days. Check the tag shows under the key in the list: it can't be added later. |
| `/` | `STATE_EXPORT_SSH_KEY` | `hermes-secrets` | See below. |
| `/agent-vault` | `HTTPS_PROXY` | `hermes-agent-vault` | `http://x-agent-vault:<session token>@agent-vault-proxy.agent-vault.svc:17323`, from a new session on bundle `hermes`, expiry **Never** (homekube-apps README, "Agent Vault proxy (human step)"). |

The state-export deploy key (zsh; the private half goes straight to the clipboard):

```sh
d=$(mktemp -d) && ssh-keygen -q -t ed25519 -N '' -C hermes-state-export -f "$d/key"
cat "$d/key.pub"     # → herminator-state: Settings → Deploy keys → Add, "Allow write access"
pbcopy < "$d/key"    # → Infisical / STATE_EXPORT_SSH_KEY; then: pbcopy </dev/null
rm -rf "$d"
```

Hermes restarts within about a minute of any change (`syncConfig.resyncInterval` plus `secrets.infisical.com/auto-reload`); with `Recreate` that is a short outage. `TS_AUTHKEY` is read only on a first join, so a new one takes effect only when `hermes-tailscale-state` is lost. A changed proxy CA is a chart value (`agentVault.caCert` in homekube-apps) and restarts Hermes through `checksum/agent-vault`.

### Verify

Both Secrets are owned by their InfisicalSecrets, Hermes is up, and its exports and brokered calls work. If a Secret is missing while its InfisicalSecret reports synced, restart the operator (homekube#132 (deleted Secret not recreated)): `kubectl -n infisical-operator rollout restart deploy/infisical-controller-manager`. The identity's isolation is checked once per Terraform apply (`homekube-main` README, "Infisical configuration (human step)", with `APP=hermes NS=hermes`).

```sh
kubectl -n hermes get infisicalsecret          # hermes-secrets, hermes-agent-vault: READY True
for s in hermes-secrets hermes-agent-vault; do
  kubectl -n hermes get secret $s -o jsonpath="$s: {.metadata.ownerReferences[*].kind}{'\n'}"   # InfisicalSecret only
done
kubectl -n hermes get pods                     # hermes: all containers ready
kubectl -n hermes logs deploy/hermes -c state-export --since=2h | tail -5   # a push to herminator-state
kubectl -n hermes exec deploy/hermes -c hermes -- curl -sv -o /dev/null https://api.tavily.com 2>&1 | grep issuer   # CN=Infisical Agent Vault Proxy
kubectl -n agent-vault logs deploy/agent-vault-proxy --since=10m | grep '"decision":"brokered"' | tail -3   # after a web search from Hermes
```

The state export runs hourly; to see one sooner, check `herminator-state`'s latest commit after the next run. Then ask Hermes to hand a task to a workspace.

### Cutover from sealed secrets

One-time, homekube#126 (Hermes's secrets from Infisical). homekube-apps tracks this repo's `HEAD`, so merging is the cutover. Every value is new.

1. Enter all four new values in Infisical (table above) and add the new deploy key to `herminator-state`. Keep the old deploy key, Tailscale key and Agent Vault session.
2. Merge, and right after ArgoCD syncs run **Verify**'s first two commands. A `CreateContainerConfigError` in the first minute is expected: the new pod starts before the operator has written the Secrets. The operator restarts Hermes on its first reconcile, even if the Secret it writes is then deleted with the SealedSecret (homekube#132 (deleted Secret not recreated)); `API_SERVER_KEY` and `HTTPS_PROXY` are required, so a missing Secret leaves Hermes down until the operator restart.
3. Run the rest of **Verify**.
4. Remove the old deploy key from `herminator-state`, revoke the old Tailscale auth key and the old Agent Vault session, then confirm the next state export still succeeds. Until then, reverting the merge restores the SealedSecrets with the old values.

## Layout

- `chart/` — Helm chart for hermes-agent (this repo's deliverable)
- `docs/adr/` — architecture decision records
- `docs/agents/` — how the Matt Pocock skills use this repo
- `docs/archive/` — read-only history: decision log, changelog, Spec 001, OpenSpec specs and changes
- `GLOSSARY.md` — domain terms
- `local/` — local trial setup (Docker Compose), superseded by the Helm chart

## Related

- Cluster: [`homekube`](https://github.com/jangroth/homekube) (`/Users/jan/Projects/kube/homekube`) — ArgoCD app-of-apps GitOps cluster this chart deploys onto. The `hermes` Application and its image pins live in [`homekube-apps`](https://github.com/jangroth/homekube-apps).

See [`CLAUDE.md`](CLAUDE.md) for the working approach.
