# Spec 001 — Deploy Hermes Agent to homekube

**Status:** Done — deployed, live, and verified against the running cluster on 2026-08-22. All acceptance criteria checked.
**Date:** 2026-08-14
**Revised:** 2026-08-16 — review pass against the live cluster, plus a same-day second pass fixing internal contradictions found in spec review; see "Revisions" below. **2026-08-17** — chart built and validated (`chart/`); Constraint C resolved; two spec assumptions corrected (no Dex client secret; wrong Tailscale state env var name). See "Implementation Status" below. **2026-08-18** — real `API_SERVER_KEY` and a reusable/tagged/non-ephemeral Tailscale auth key generated and sealed into the chart (rollout step 5 done). **2026-08-22** — rollout steps 6–9 done (chart 0.1.1→0.1.8 fixing crashloop, Host header, tailscale authkey, dashboard/OAuth bind, asymmetric routing, and config.yaml seeding along the way — see CHANGELOG.md); acceptance checklist walked and verified live; spec closed.

## Implementation Status (2026-08-18)

**Phase 1 — chart build: done.** `chart/` exists in this repo: `Chart.yaml`, `values.yaml`, and templates for the PVC, ConfigMap, SealedSecret shape, ServiceAccount/Role/RoleBinding + tailscale state Secret, cert-manager `Certificate`, three-container Deployment, and Services. `helm lint` and `helm template` + `kubectl apply --dry-run=client` (validated against the live cluster's actual API schema) both pass clean. Nothing has touched the live cluster or another repo.

**Phase 2 — in progress.** Rollout step 5 done 2026-08-18: real `API_SERVER_KEY` generated, a reusable/tagged (`tag:hermes`)/non-ephemeral Tailscale auth key minted, both sealed via `kubeseal --raw` for namespace `hermes`/name `hermes-secrets` directly into `chart/templates/sealedsecret.yaml`'s ciphertext values — plaintext never touched disk or git. Chart re-linted clean. Still open: pushing this repo, editing `homekube-apps`, and syncing ArgoCD — each is cross-repo or a live-cluster change, gated on explicit go-ahead per this repo's trust model. **Pick up at rollout step 6** below.

**Resolved while building** (previously blocking "Open Questions" / constraints):
- **Constraint C** (how hermes trusts `homekube-ca`): resolved as option (b) — mount the CA cert, set `NODE_EXTRA_CA_CERTS`/`SSL_CERT_FILE`/`REQUESTS_CA_BUNDLE`. Same fix homekube already uses for Homepage's ArgoCD widget. See [DECISIONS.md #008](../decisions/DECISIONS.md#008).
- **OIDC callback path**: confirmed `/auth/callback` from hermes's docs — the spec's original assumption was correct, no change needed.
- **Aperture's tailnet IP**: `100.126.29.31` (device `ai` in `tailscale status`, active).

**Corrections found while building** (spec text below is corrected in place; noting here for a quick diff against the earlier read):
- **There is no Dex client secret.** hermes's self-hosted OIDC is a public PKCE client — no client secret exists anywhere in this flow (docs: "a public PKCE client — no client secret"; env var table has `ISSUER`/`CLIENT_ID`/`SCOPES` only). Decision 4 doesn't apply; `templates/secret.yaml` was removed from the chart. The homekube-apps Dex static client needs `public: true`, no `secret:` field — not the shared string originally planned. See [DECISIONS.md #002 amendment](../decisions/DECISIONS.md#002--dex-client-secret-is-a-plain-shared-string-not-sealed-2026-08-14).
- **`templates/service.yaml` is two Services, not one.** A `LoadBalancer`-type Service exposes every port it lists externally, so the gateway (`:8642`, meant to stay internal-only) can't share the VIP-facing Service with `:443`. Chart has `hermes` (LoadBalancer, 443 only) and `hermes-gateway` (ClusterIP, 8642).
- **Tailscale state env var is `TS_KUBE_SECRET=<secret-name>`, not `TS_STATE=kube:<secret-name>`** — confirmed against Tailscale's own Docker parameter reference; the latter doesn't exist as a documented env var.

Full detail in `CHANGELOG.md`'s 2026-08-17 entry.

## Problem

The local Docker Compose setup was a trial to see what Hermes Agent looks like and how it behaves — that trial is done. We're now rolling Hermes Agent out properly onto the homekube Raspberry Pi cluster: always-on, reachable the same way the cluster's other personal-dashboard apps are, and without the dashboard sitting behind weak HTTP basic auth.

## Current State

- `local/docker-compose.yml`: single `hermes` service, `nousresearch/hermes-agent:latest`, gateway API on `8642`, dashboard on `9119` (loopback-only), bind-mounts `~/.hermes` → `/opt/data`, dashboard protected by HTTP basic auth, placeholder `API_SERVER_KEY`.
- `~/.hermes` (~370MB): sqlite state (`state`/`kanban`/`projects`/`response_store`.db), sessions, workspace, logs, config/auth files. Confirmed disposable — no migration needed.
- No real LLM provider secrets configured yet (fresh start; today's env values are all placeholders).
- Image confirmed arm64-capable (already run locally on Apple Silicon).
- hermes ships a documented, built-in **self-hosted OIDC** dashboard-auth mode (config keys `dashboard.oauth.provider: self-hosted` / `dashboard.oauth.self_hosted.*`, env `HERMES_DASHBOARD_OIDC_*`) explicitly meant for providers like Authentik/Keycloak/Authelia/Zitadel — Dex qualifies as a generic OIDC provider for this purpose. Docs: [Web Dashboard](https://hermes-agent.nousresearch.com/docs/user-guide/features/web-dashboard), [Environment Variables](https://hermes-agent.nousresearch.com/docs/reference/environment-variables).
- homekube (`/Users/jan/Projects/kube/homekube`): ArgoCD app-of-apps GitOps (`homekube-apps` repo), Cilium LB-IPAM VIP pool `192.168.86.241–251` (already Tailscale-reachable via the pi nodes' advertised subnet route `192.168.86.240/28` — no separate Tailscale operator needed), Longhorn storage, sealed-secrets, Dex OIDC IdP already federated with ArgoCD and Grafana via `staticClients`, cert-manager with a `homekube-ca` internal ClusterIssuer, no ingress controller (deferred cluster-wide).

### Verified against the live cluster (2026-08-16)

Facts below were checked directly, not assumed. They change several implementation details — see "Revisions".

| Claim | Result |
|---|---|
| `192.168.86.246` free | **Yes.** In use: `.241` argocd-server, `.242` longhorn-ui, `.243` grafana, `.244` dex, `.245` homepage. |
| Dex issuer URL | **`https://pi0.taild13083.ts.net/dex`** — a MagicDNS hostname, *not* the `.244` VIP. Both ArgoCD and Grafana use this exact string. |
| Dex TLS | Serves HTTPS on `:5554` (svc port `443`) with the `dex-tls` cert from `homekube-ca`; plaintext HTTP on `:5556`. |
| How existing clients trust `homekube-ca` | Two different answers. ArgoCD embeds the CA PEM as `rootCA:` in `argocd-cm`'s `oidc.config`. Grafana avoids the problem — browser-facing `auth_url` is HTTPS, but `token_url`/`api_url` point at plaintext `http://dex.dex.svc.cluster.local:5556/dex`. |
| `ai.taild13083.ts.net` resolvable from a pod | **No — NXDOMAIN.** Confirmed with a busybox pod against CoreDNS. |
| `pi0.taild13083.ts.net` resolvable from a pod | Yes, but only because CoreDNS has an explicit `hosts { 192.168.86.244 pi0.taild13083.ts.net }` override. Nothing resolves tailnet names generally. |
| sealed-secrets | Running, but in **`kube-system`** (not a `sealed-secrets` namespace); `sealedsecrets.bitnami.com` CRD present. |
| ClusterIssuers | `homekube-ca` and `selfsigned-bootstrap`, both Ready. Existing `Certificate`s: argocd, dex, grafana — same shape as ours. |
| StorageClass | `longhorn` is default, `ALLOWVOLUMEEXPANSION=true`, **`RECLAIMPOLICY=Delete`**. |
| Upstream issue #42780 | **Real**, and matches the described symptom: *"[Bug]: HERMES_DASHBOARD_PUBLIC_URL not respected for self-hosted OIDC callback in Docker / reverse proxy setup"*, opened 2026-06-09. Note it is **closed** — the fix may already be in the tag we pin. |

## Decisions (confirmed with user, 2026-08-14)

1. **Manifest format: Helm chart**, maintained in *this* repo (`chart/`). homekube-apps' ArgoCD `Application` references it as a git source — same app-of-apps shape as the `dex` app (chart-based), not the vendored-raw-manifests shape used for Homepage.
2. **Exposure:** dedicated Cilium LB-IPAM VIP (`192.168.86.246`, next free in the pool), reachable via the cluster's existing Tailscale subnet route — same pattern as Homepage/Grafana/Longhorn/Dex. No Wi-Fi-only access, no new Tailscale-operator component.
3. **No basic auth.** Dashboard auth uses hermes's built-in self-hosted OIDC, federated to homekube's existing Dex — same shape as ArgoCD/Grafana's Dex `staticClients`. Because homekube has no ingress controller, and both ArgoCD and Grafana went HTTPS-only when they joined Dex, hermes gets a small TLS-terminating **nginx sidecar** in front of its plaintext dashboard port, certificate issued by the existing `homekube-ca` ClusterIssuer.
   *[Revised 2026-08-16]* The OIDC **issuer** is `https://pi0.taild13083.ts.net/dex`, not the `.246` or `.244` IP — issuer matching is strict and an IP form fails discovery and `iss` validation. hermes must also trust `homekube-ca` to complete the back-channel token exchange; mechanism is an open question (see below).
4. **Dex client secret is a plain shared string, not sealed** — reuses homekube's own DECISION-040 precedent: an internal, Tailscale-gated shared secret between two trusted in-cluster OIDC endpoints is low-value and not worth sealed-secrets ceremony. Trivial to upgrade later if that judgment changes.
   *[Corrected 2026-08-17]* Moot, not wrong: hermes's self-hosted OIDC turns out to be a public PKCE client with **no client secret at all**. There's nothing to seal or share — see "Implementation Status" above and DECISIONS.md #002's amendment.
5. **Storage:** fresh Longhorn PVC. No migration of existing `~/.hermes` data — user confirmed none of it is precious.
6. **Cross-repo bookkeeping:** this repo owns its own spec/decision/changelog. homekube's own `DECISIONS.md`/`CHANGELOG.md`/README "Deployed Components" table also get an entry once the ArgoCD Application actually lands there, per homekube's own "source reflects runtime" convention.
7. **Issue tracking:** herminator's own GitHub Issues — it's a distinct app/product, not cluster infra, so it doesn't join the shared `jangroth/homekube` tracker. Reuses homekube's `agent-safe` label convention: an issue gets `agent-safe` only if it's an unambiguous, reversible, PR-only fix with no open design decision and no physical/external-account step.
8. **LLM connectivity: Aperture by Tailscale**, matching the already-validated local config (`provider: aperture`, `type: openai_compatible`, `base_url: http://ai.taild13083.ts.net/v1`). The hermes pod gets a third container — the official `tailscale/tailscale` sidecar — giving it its own tailnet node identity to reach Aperture. Scoped entirely to this repo's chart; no changes to homekube's shared cluster networking. Resolves "real LLM provider secret management" as a separate concern: Aperture centralizes provider keys server-side, hermes never holds them.
   *[Revised 2026-08-16]* The sidecar delivers **routing but not name resolution**, and it opens an unintended inbound path. Both are addressed in "Constraints discovered in review" below; the decision itself stands.

## Revisions (2026-08-16)

A review pass checked the spec's factual claims against the live cluster. The approach survives; these details did not.

**Corrected:**
- Decision 8's premise that the sidecar provides "MagicDNS resolution + routing" is half right — see Constraint A. This also corrects DECISIONS.md #007, which is annotated accordingly.
- The Dex issuer is a MagicDNS hostname, not an IP (Decision 3).
- sealed-secrets lives in `kube-system`.

**Added to scope:** `hostAliases` for Aperture, `--shields-up` on the sidecar, `strategy: Recreate`, PVC retention annotations, a CA-trust path to Dex, and a real `API_SERVER_KEY`.

### Second pass (2026-08-16, spec review)

A consistency review of the spec itself (not the cluster) caught one contradiction and two details that would not have worked as written:

- **`API_SERVER_KEY` is now sealed.** The Approach table had it in the plain `Secret` and in `values.yaml` while the acceptance criteria required it "sealed, never plaintext in any commit" — both couldn't be true. Resolved toward sealed: Constraint B makes this key the *only* guard on `:8642`, which is exactly the "real blast radius" test that separates sealed from plain (Decision 4).
- **The tailscale state-Secret RBAC could never have worked.** RBAC `resourceNames` cannot constrain the `create` verb, so a Role scoped to one named Secret cannot allow tailscaled to *create* that Secret at runtime. The chart now templates an empty state Secret; tailscaled only ever `get`/`update`/`patch`es it.
- **The loopback-bound dashboard breaks default probes.** kubelet directs `tcpSocket`/`httpGet` probes at the *pod IP*, so a probe on `:9119` would always fail once the dashboard binds `127.0.0.1` (Constraint B) — instant crashloop. Probes moved to `:8642` (hermes container) and `:443` (nginx). *(Constraint B's loopback bind was itself reversed 2026-08-19 — see that section — but the probe placement is unaffected either way and stayed on `:8642`/`:443`.)*
- Smaller items: `TS_USERSPACE=false` must be set explicitly — containerboot defaults to userspace mode, in which the hermes container's outbound traffic would *not* transparently reach Aperture and Decision 8 silently fails. Never add `--accept-routes` to the sidecar — it would hairpin in-pod traffic to the `192.168.86.240/28` VIPs (including Dex at `.244`) out over the tailnet. The Tailscale auth key must be **reusable, tagged, non-ephemeral** (state persists across restarts; an ephemeral key deletes the device when it goes offline, defeating the no-orphaned-device acceptance check). And hermes's actual OIDC callback path must be confirmed before the Dex `redirectURIs` entry lands — `/auth/callback` is currently an assumption.

## Constraints discovered in review

### A. Aperture's MagicDNS name does not resolve inside the pod

`ai.taild13083.ts.net` returns **NXDOMAIN** from a cluster pod (verified). The Tailscale sidecar shares the pod's *network* namespace — routes and the `tailscale0` interface — but **not `/etc/resolv.conf`**, which kubelet writes per-container. So hermes resolves via CoreDNS, gets NXDOMAIN, and never reaches the tailnet route that is sitting right there. This is consistent with homekube's own Decision 013 (pods deliberately kept on public resolvers); the cluster's existing workaround for the one tailnet name it needs is a hardcoded CoreDNS `hosts` entry for `pi0`.

**Chosen fix:** pod-level `hostAliases` pinning Aperture's `100.x` tailnet address. Keeps Decision 8's "no changes to homekube's shared cluster networking" promise, unlike extending the CoreDNS `hosts` block. Requires Aperture's tailnet IP, which is stable per-node; record it in `values.yaml` with a comment explaining why it is an IP and not a name.

*Rejected:* `dnsPolicy: None` + `dnsConfig` listing `100.100.100.100` — works, but makes every DNS lookup in the pod depend on tailscaled having finished starting, for one hostname's benefit.

### B. The Tailscale sidecar exposes the whole pod to the tailnet

In kernel mode the pod acquires its own tailnet identity, and the Compose config binds `HERMES_DASHBOARD_HOST=0.0.0.0` and `API_SERVER_HOST=0.0.0.0`. Carried over unchanged, any tailnet device could reach `http://hermes-aperture:9119` — the dashboard, plaintext, no TLS, no Dex — and `:8642`, which this spec declares "internal only (ClusterIP)". That silently defeats Decision 3.

**Fix, all three:**
- `TS_EXTRA_ARGS=--shields-up` on the sidecar — blocks inbound connections to the tailnet node entirely. It only ever needs to make outbound calls to Aperture.
- ~~Bind the dashboard to `127.0.0.1`.~~ **Reversed 2026-08-19 (chart 0.1.5, `herminator@cd67b75`).** This was live briefly and turned out backwards: `HERMES_DASHBOARD_HOST=127.0.0.1` doesn't just narrow the listen scope — hermes itself reads it as "no external access needed" and disables its own Dex OAuth gate (`__HERMES_AUTH_REQUIRED__=false`), plus applies loopback-only WebSocket Origin rules that fought nginx's proxying (reconnect-loop, code 1006). That shipped a dashboard with **no auth at all**, the opposite of what this fix was for. Dashboard now binds `0.0.0.0` so the OAuth gate actually engages. The inbound-exposure risk this bullet was guarding against is still covered — by `--shields-up` above and by the dashboard having no Service pointing at `:9119` except through the nginx/Dex front door — neither of which depended on the loopback bind. See [DECISIONS.md #007's 2026-08-22 amendment](../decisions/DECISIONS.md#007).
- Keep the gateway on `0.0.0.0` so the ClusterIP Service still works for future in-cluster consumers, and give `API_SERVER_KEY` a real generated value — it is now the only thing guarding `:8642` in-cluster, and today it is the placeholder string `your-custom-local-secret`. Being a real guard, it ships **sealed** alongside the Tailscale auth key, not in the plain Secret (second-pass revision).

### C. hermes must trust `homekube-ca` to talk to Dex

Dex serves its issuer over TLS with a `homekube-ca`-signed cert, so hermes's back-channel discovery and token exchange will fail x509 verification out of the box. Both existing clients had to solve this and solved it differently (ArgoCD embeds `rootCA:`; Grafana routes the back channel over plaintext ClusterIP). Note Grafana can only split channels because it configures each endpoint URL individually — hermes's self-hosted OIDC surface looks issuer-only + discovery, so the Grafana route is likely unavailable to us. Which options hermes actually supports is not yet known — see Open Questions. This must be settled **before** writing `templates/deployment.yaml`, since the three candidate fixes have different chart shapes.

**Resolved 2026-08-17:** option (b). hermes's docs confirm no native custom-CA config exists (option (a) off the table), and option (c) was already flagged unlikely. `chart/templates/configmap.yaml` carries `homekube-ca-secret`'s `ca.crt` as a literal, mounted at `/etc/ssl/certs/homekube/homekube-ca.crt`, with `NODE_EXTRA_CA_CERTS`/`SSL_CERT_FILE`/`REQUESTS_CA_BUNDLE` all pointed at it (hermes's runtime language isn't confirmed, so all three are set — unused ones are harmless). Directly precedented: Homepage's ArgoCD widget solves the identical problem the identical way. See DECISIONS.md #008.

## MVP Scope

**In:**
- hermes-agent pod running on homekube, Longhorn-backed persistent `/opt/data`
- Dashboard reachable at `https://192.168.86.246`, Dex-authenticated, no basic auth
- Gateway API (`8642`) internal only (ClusterIP), guarded by a real generated `API_SERVER_KEY`
- LLM connectivity via Aperture, reached through a Tailscale sidecar in the hermes pod (Decision 8), with `hostAliases` for name resolution (Constraint A) and `--shields-up` to keep the sidecar outbound-only (Constraint B)
- Tailscale auth key sealed via sealed-secrets (`SealedSecret`, decrypted in-cluster) — not plaintext in git, unlike the low-value Dex secret (Decision 2 doesn't apply here; this key has real blast radius)
- ArgoCD-managed (this repo's Helm chart as the git source), auto-sync + self-heal
- Sane chart defaults for a Pi 5 node; no tuning pass

**Deferred — explicitly out of scope for MVP, tracked as follow-up issues in this repo:**
- Exposing/protecting the gateway API externally
- Observability: Prometheus scrape / Grafana dashboard / Homepage tile
- Longhorn backup/snapshot policy for the PVC
- Resource request/limit tuning based on observed usage
- CI (chart lint, etc.) for this repo
- HA / multiple replicas — not applicable, hermes is single-instance by design (sqlite + lockfiles)

## Approach

### 1. Helm chart (`chart/`)

| File | Contents |
|---|---|
| `Chart.yaml` | `hermes`, `version: 0.1.0` (must be valid SemVer — "v0" is not) |
| `values.yaml` | image tag, VIP, OIDC issuer/client id *(no client secret — see 2026-08-17 correction above)*, Aperture base URL **and pinned tailnet IP** (Constraint A), **sealed** ciphertexts for both the Tailscale auth key and `API_SERVER_KEY` (never the plaintext values — second-pass revision), resource requests/limits, PVC size |
| `templates/pvc.yaml` | Longhorn-backed `PersistentVolumeClaim`, RWO, default 5Gi (current usage ~370MB + headroom). Annotated `helm.sh/resource-policy: keep` and `argocd.argoproj.io/sync-options: Prune=false` — the default StorageClass reclaims `Delete`, so an app delete or an immutable-field change would otherwise destroy the volume, and there is no backup policy yet (deferred) |
| `templates/configmap.yaml` | hermes `config.yaml` overrides — `dashboard.public_url` (see gotcha below), OIDC issuer + client id `https://pi0.taild13083.ts.net/dex`, and `provider: aperture` — plus the `homekube-ca.crt` literal (Constraint C) and the nginx sidecar config |
| ~~`templates/secret.yaml`~~ | **Removed 2026-08-17.** Was going to hold `HERMES_DASHBOARD_OIDC_CLIENT_SECRET` — that env var doesn't exist; hermes's self-hosted OIDC is a public PKCE client with no client secret. |
| `templates/sealedsecret.yaml` | `SealedSecret` (bitnami-labs/sealed-secrets, running in homekube's `kube-system`) holding the Tailscale auth key (`TS_AUTHKEY`) and `API_SERVER_KEY` — both real credentials, encrypted at rest in git, decrypted in-cluster only. The auth key must be **reusable, tagged, non-ephemeral** (second-pass revision). Seal for namespace `hermes` specifically; SealedSecrets are scoped to namespace + name |
| `templates/serviceaccount.yaml` | scoped `ServiceAccount` + `Role`/`RoleBinding` (`get`/`update`/`patch` on the one named state Secret via `resourceNames`) so the Tailscale sidecar can persist its node state via `TS_KUBE_SECRET=<secret-name>` *(corrected 2026-08-17 — the previously-written `TS_STATE=kube:<secret-name>` isn't a real containerboot env var; `TS_KUBE_SECRET` is)* — the one exception to "no custom RBAC for MVP". **The chart templates the state Secret itself, empty** — RBAC `resourceNames` cannot constrain `create`, so a scoped Role could never let tailscaled create it at runtime (second-pass revision); pre-creating it keeps the Role tight. ArgoCD must not fight tailscaled's writes to it: add an `ignoreDifferences` entry for the Secret's `data` in the Application |
| `templates/certificate.yaml` | cert-manager `Certificate`, issued by `homekube-ca` ClusterIssuer, `ipAddresses: ["192.168.86.246"]`, output secret `hermes-tls` |
| `templates/deployment.yaml` | `replicas: 1`, **`strategy: Recreate`** (RWO Longhorn volume — the default RollingUpdate deadlocks waiting for the old pod to release it, and any overlap risks concurrent writers on the sqlite files; the spec already notes hermes is single-instance by design). `hostAliases` for Aperture (Constraint A). Three containers: `hermes` (PVC at `/opt/data`, configmap mount, CA-trust env vars (Constraint C), `API_SERVER_KEY` from the sealed secret, dashboard bound to `0.0.0.0:9119` *(corrected 2026-08-22 — not `127.0.0.1`; see Constraint B, reversed 2026-08-19)*, gateway on `0.0.0.0:8642`), `nginx` sidecar (mounts `hermes-tls`, terminates `:443`, proxies to `127.0.0.1:9119` with `X-Forwarded-*` headers), and `tailscale` sidecar (official `tailscale/tailscale` image, `NET_ADMIN` + `/dev/net/tun`, **`TS_USERSPACE=false`** — containerboot defaults to userspace mode, which breaks transparent outbound routing; second-pass revision — `TS_AUTHKEY` from the sealed secret, `TS_KUBE_SECRET=<secret-name>` *(corrected 2026-08-17)*, `TS_EXTRA_ARGS=--shields-up`, **no `--accept-routes`**, hostname `hermes-aperture`). Probes: `tcpSocket` on `:8642` for hermes and `:443` for nginx — never `:9119`, which binds loopback while kubelet probes the pod IP (second-pass revision) |
| `templates/service.yaml` | **Two Services (corrected 2026-08-17)** — a `LoadBalancer`-type Service exposes every port it lists on the external VIP, so `:8642` can't share the VIP Service with `:443` as originally written here. `hermes`: `type: LoadBalancer`, `io.cilium/lb-ipam-ips: "192.168.86.246"`, port 443 → nginx sidecar only. `hermes-gateway`: `type: ClusterIP`, port 8642 → hermes container, internal only |

No `namespace.yaml` template — the `hermes` namespace is created via the ArgoCD Application's `CreateNamespace=true` sync option, matching Dex/Homepage.

### 2. Known gotcha: `dashboard.public_url`

hermes has a documented bug ([upstream issue #42780](https://github.com/NousResearch/hermes-agent/issues/42780)) where `HERMES_DASHBOARD_PUBLIC_URL` isn't reliably honored for the OIDC callback URL in Docker. Confirmed workaround: set `dashboard.public_url` directly in the mounted `config.yaml` instead of the env var. The chart's `configmap.yaml` does this directly (`https://192.168.86.246`).

The issue is **closed** upstream, so the fix may already be present in the tag we pin. Setting `public_url` in `config.yaml` is correct either way, so keep the workaround; just don't treat the env var as broken-by-definition when debugging.

### 3. Dex changes (homekube-apps repo, separate change when we get there)

Add to `dex.yaml`'s inline `staticClients` (note: this renders into the `dex` **Secret**, not a ConfigMap):

```yaml
- id: hermes
  name: Hermes
  public: true   # public PKCE client, no client secret — see 2026-08-17 correction
  redirectURIs:
    - https://192.168.86.246/auth/callback
```

*[Corrected 2026-08-17]* The `/auth/callback` path is confirmed from hermes's docs, not an assumption — matches what's written above. There is no `secret:` field: hermes's self-hosted OIDC is a public PKCE client (see Implementation Status, Decision 4's correction, DECISIONS.md #002 amendment).

New `applications/wave-03-apps/hermes.yaml` ArgoCD `Application`: git source → this repo (`chart/`), destination namespace `hermes`, `argocd.argoproj.io/sync-wave: "3"` (after Dex/wave 02, alongside Homepage), `automated: {prune: true, selfHeal: true}`, `syncOptions: [CreateNamespace=true]`, plus the `ignoreDifferences` entry for the tailscale state Secret. Append to root `applications/kustomization.yaml`. homekube's own `DECISIONS.md`/`CHANGELOG.md`/README get an entry (Decision 6).

### 4. Rollout order

1. ~~Confirm `192.168.86.246` is still free (`kubectl get svc -A | grep LoadBalancer`) and that `homekube-ca`/cert-manager are healthy.~~ **Done 2026-08-14/17** — confirmed free, ClusterIssuers Ready.
2. ~~Settle Constraint C ... confirm the OIDC callback path...~~ **Done 2026-08-17** — see "Implementation Status" / DECISIONS.md #008.
3. ~~Get Aperture's tailnet IP for `hostAliases` (Constraint A).~~ **Done 2026-08-17** — `100.126.29.31`.
4. ~~Build the chart in this repo; `helm lint` / `helm template` locally.~~ **Done 2026-08-17** — `chart/`, lint + template + dry-run-client all clean.
5. ~~Generate `API_SERVER_KEY` and mint a reusable, tagged, non-ephemeral Tailscale auth key; seal both for namespace `hermes`.~~ **Done 2026-08-18** — `API_SERVER_KEY` generated (`openssl rand -base64 32`), Tailscale auth key minted (reusable, `tag:hermes`, non-ephemeral), both sealed via `kubeseal --raw` straight into `chart/templates/sealedsecret.yaml`'s ciphertext values. (No Dex client secret to generate — none exists, see Decision 4's correction.)
6. ~~Push this repo's chart first...~~ **Done.**
7. ~~Land the homekube-apps changes (Dex static client + new `hermes.yaml` Application), sync, verify Dex serves the new client.~~ **Done** — homekube DECISIONS.md #052, `homekube-apps@9b5a358`.
8. ~~Sync the hermes Application.~~ **Done.**
9. ~~Walk the acceptance list below.~~ **Done 2026-08-22** — see checked items and evidence below.
10. Update homekube's docs per Decision 6. **Done** — homekube README "Deployed Components"/"Resource Budget" tables, CHANGELOG.md, DECISIONS.md #052 all carry the Hermes entries.

## Acceptance

Verified live against the running cluster on 2026-08-22 (pod `hermes-59c88d9869-z5b8p`, 24h uptime, chart 0.1.8).

- [x] `kubectl get pods -n hermes` — Running, all three containers ready. Confirmed: `3/3 Running`, 0 restarts.
- [x] `https://192.168.86.246` from a Tailscale-connected client redirects to Dex login; completing it lands back on the authenticated hermes dashboard. Confirmed via nginx access logs: ongoing live browser sessions from a tailnet client (`/api/auth/ws-ticket` → 200, `/api/mcp/*`, `/channels` all 200) — this is real day-to-day usage, not just a synthetic check.
- [x] hermes completes OIDC discovery against `https://pi0.taild13083.ts.net/dex` with no x509 error in its logs (Constraint C). No Dex/OIDC-related x509 errors in container logs — the only `CERTIFICATE_VERIFY_FAILED` entries are an unrelated Telegram-plugin egress issue (see note below), not Dex/CA-trust related.
- [x] No basic auth anywhere — old `HERMES_DASHBOARD_BASIC_AUTH_*` vars gone entirely. Confirmed: no `BASIC_AUTH` string anywhere in the live Deployment spec.
- [x] From another tailnet device, `hermes-aperture:9119` and `:8642` are **not** reachable — `--shields-up` holds and the dashboard has no non-TLS, non-OIDC path (Constraint B). Directly tested from another tailnet device (`darth`, `100.93.165.84`): both `100.84.127.40:9119` and `:8642` connection-timed-out. (tailscaled's health check does flag an iptables `filter`-table init failure on the Pi's kernel — worth a closer look eventually — but the live connectivity test confirms shields-up is in fact blocking inbound.)
- [x] `/opt/data` actually persists across a pod restart (PVC bound, Longhorn-backed). Confirmed: `hermes-data` PVC `Bound`, 5Gi, 2d17h age — outlived multiple pod recreates across chart 0.1.1→0.1.8.
- [x] A rollout completes rather than deadlocking on the RWO volume — proves `strategy: Recreate`. Confirmed: live Deployment has `strategy.type: Recreate`; chart has rolled 0.1.1 through 0.1.8 (8 releases, each a fresh rollout) without a deadlock.
- [x] Tailscale sidecar shows up as its own device in the tailnet admin console; hermes can reach Aperture and complete an actual LLM request through it. Confirmed: `hermes-aperture` (`100.84.127.40`) listed in `tailscale status`; the `ai` (Aperture) peer shows `active` with real tx/rx traffic; gateway logs show live session activity against a real model (`nvidia/nemotron-3-ultra-550b-a55b:free`).
- [x] Sidecar survives a pod restart without creating a duplicate/orphaned tailnet device. Confirmed: exactly one `hermes-aperture` device in `tailscale status` despite 8 chart-version rollouts (each a pod recreate) — no orphans accumulated, state persistence via `TS_KUBE_SECRET` works and ArgoCD's `ignoreDifferences` on that Secret is holding.
- [x] ArgoCD shows the app Synced/Healthy. Confirmed: `Synced` / `Healthy`.
- [x] No plaintext high-value credentials in git. Confirmed: `chart/templates/sealedsecret.yaml` holds only `encryptedData` ciphertext for `API_SERVER_KEY`/`TS_AUTHKEY`; no `secret.yaml` template exists (no Dex client secret — public PKCE client); grepped the chart tree for plaintext key/PEM patterns, none found.

**Note (out of MVP scope, worth a follow-up issue):** container logs show the Telegram platform plugin failing with `CERTIFICATE_VERIFY_FAILED: self-signed certificate in certificate chain` on every connect attempt — likely `NODE_EXTRA_CA_CERTS`/`SSL_CERT_FILE`/`REQUESTS_CA_BUNDLE` (added for Constraint C's Dex trust) now also applying to Telegram's egress path, which doesn't go through `homekube-ca`. Unrelated to this spec's acceptance criteria (Telegram isn't in MVP scope) but a real live issue — recommend filing it.

## Open Questions

- ~~**Constraint C — how does hermes trust `homekube-ca`?**~~ **Resolved 2026-08-17** — option (b), mount the CA PEM + CA-bundle env vars. See "Implementation Status" above and [DECISIONS.md #008](../decisions/DECISIONS.md#008).
- Exact resource requests/limits — starting with a conservative guess (~512Mi/500m request, 1Gi/1cpu limit); revisit once real usage is observed (deferred item).
- Health-probe paths for hermes's dashboard/gateway aren't documented anywhere I've found — starting with `tcpSocket` probes on `:8642` (hermes) and `:443` (nginx); `:9119` is unusable for probes since it binds loopback and kubelet probes the pod IP. Tighten if hermes ships real `/healthz`-style endpoints.
- Whether the chart's version should track upstream image tags 1:1 or pin more conservatively — not blocking MVP.
- Whether Aperture's tailnet IP should be reserved/pinned on the Tailscale side, given `hostAliases` hardcodes it (Constraint A). Low risk, but a silent breakage if that node is ever recreated.
