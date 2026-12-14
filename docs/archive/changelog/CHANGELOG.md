# Changelog

All notable changes to the herminator project.

Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Entries are reverse-chronological; each dated section groups changes by type:

- **Added** — new components, files, or capabilities
- **Changed** — modifications to existing config, versions, or behaviour
- **Removed** — deletions and decommissioning
- **Fixed** — bug fixes
- **Operational** — manual interventions, recoveries, one-off ops actions
- **Decisions** — links to `DECISIONS.md` entries created on this day

## 2026-12-09

### Changed

- `chart/`: the state export ignores the four `/opt/data` entries it had listed as unclassified. `log_hash_salt`, the secret salt Hermes hashes identifiers in logs with, joins credentials and tokens; `tui-pending-inputs`, the TUI's journal of unprocessed input, joins the CLI input history; `gateway`, which holds only the restart-loop guard's timestamps, joins runtime state; `.npm`, npm's debug logs and update-check marker, joins regenerable caches. Chart bumped to 0.2.2.

## 2026-12-01

### Added

- `openspec/specs/package-drift-detection/`: from archiving [`rebaseline-on-image-change`](../openspec/changes/2026-12-01-rebaseline-on-image-change/). The watchdog reports drift against the baseline for the running image. On a Hermes version change it retakes the image-provided domains, keeps the old baseline and reports the change once. Only installed apt packages count. Closes #36 (package manifest watchdog reports image-bump packages as drift).

## 2026-11-29

### Changed

- `chart/files/state-export/run.sh` installs the deploy key with `awk 1`, restoring a final newline that pasting the key into Infisical can drop; without it, ssh rejects the key as "invalid format" and the export fails. Chart bumped to 0.2.1.
- `chart/`: Hermes's secrets come from Infisical instead of sealed-secrets ([`hermes-secrets-from-infisical`](../openspec/changes/2026-11-29-hermes-secrets-from-infisical/), homekube#126 (Hermes's secrets from Infisical)). InfisicalSecrets `hermes-secrets` (project `hermes` root) and `hermes-agent-vault` (folder `/agent-vault`) replace the two SealedSecrets, with service account `infisical-auth` bound to `system:auth-delegator`. The Agent Vault block is on when `agentVault.caCert` is set; `checksum/agent-vault` covers the CA only, and value changes restart Hermes through `secrets.infisical.com/auto-reload`. `TS_AUTHKEY` is optional. **Breaking values:** `sealedSecret.*` and `agentVault.encryptedHttpsProxy` are removed; `infisical.*` is added. Chart bumped to 0.2.0.
- `chart/tests/agent-vault-render.sh` checks what the off state guarantees instead of diffing against `origin/main` (#28 (agent-vault-render.sh fails on any chart change)); `chart/tests/secrets-render.sh` covers the InfisicalSecrets.
- Archived `hermes-secrets-from-infisical` after the verified cutover; `openspec/specs/credential-brokering` now keys the block on `agentVault.caCert`, sources the proxy URL from Infisical and restarts Hermes on an Infisical rotation.
- homekube-apps#170 (Drop Hermes's sealed Agent Vault session): `wave-03-apps/hermes.yaml` no longer sets `agentVault.encryptedHttpsProxy`, which the chart has ignored since 0.2.0; `agentVault.caCert` is the only Agent Vault value left. No restart (`checksum/agent-vault` unchanged).
- `package-manifest-watchdog` (on the Hermes volume, `/opt/data/scripts/package_manifest_watchdog.py`): when `hermes --version` differs from `baseline.json` `meta.hermes_version`, the watchdog saves the old baseline as `baseline.<old-version>.json`, retakes `apt` and `npm_global`, keeps `python_pm_env` and `pm_tools`, and reports the image change once instead of as drift. The apt inventory counts only installed packages. The previous script is kept as `package_manifest_watchdog.py.bak-2026-11-29`. `package-manifest/README.md` documents the per-image baseline. No chart change. OpenSpec change [`rebaseline-on-image-change`](../openspec/changes/2026-12-01-rebaseline-on-image-change/), #36 (package manifest watchdog reports image-bump packages as drift).

### Operational

- Retook the package-manifest baseline by hand for the `v0.23.4` image (homekube-apps `06d70fc`, Renovate). From 25 Nov the watchdog had reported `tmux`, `libevent-core-2.1-7t64` and `libjemalloc2`, which ship in the new image, as drift every day. The `v0.22.2` baseline is kept as `baseline.v0.22.2.json`. Then set `meta.hermes_version: v0.23.4` on the new baseline and dropped `image_digest`, so the changed watchdog doesn't rebaseline again.

### Decisions

- [013](../decisions/DECISIONS.md): scripts Hermes writes for its own cron jobs stay on the volume, not in the chart.

## 2026-11-09

### Changed

- `chart/`: `plugin-data`, where the bundled `hermes-achievements` dashboard plugin keeps its scan caches and unlocked badges, joins the runtime-state ignore patterns; the export had listed it as unclassified. Everything in it is derived from session history, which is not exported. Chart bumped to 0.1.19.

## 2026-11-08

### Added

- `openspec/specs/credential-brokering/`: Hermes's HTTPS goes through the Agent Vault proxy when configured, trusts its CA, restarts on rotation, and only the `hermes` container is proxied, from archiving `agent-vault-proxy`. Closes issue [#20](https://github.com/jangroth/herminator/issues/20).

### Changed

- `openspec/specs/state-export/` and `openspec/specs/state-overview/`: allowlist entries carry descriptions, every top-level entry of `/opt/data` is classified as exported, ignored or unclassified, unclassified entries are never exported, and the README documents all three, from archiving `classify-exported-state`. Closes issue [#25](https://github.com/jangroth/herminator/issues/25).
- `chart/`: the `herminator-state` README shows changes first: intro (linking the reference tables), Unclassified, Overview, then Exported and Ignored. `.clean_shutdown`, which Hermes writes on shutdown and removes after start, joins the runtime-state ignore patterns; the first export after rollout had listed it as unclassified. Chart bumped to 0.1.18. Part of [`classify-exported-state`](../openspec/changes/2026-11-08-classify-exported-state/) (tasks 4.1, 4.2), issue [#25](https://github.com/jangroth/herminator/issues/25).
- `chart/`: the state export classifies every top-level entry of `/opt/data` as exported, ignored or unclassified. `stateExport.paths` entries are now `{path, description}`, and new `stateExport.ignore` holds `{reason, patterns}` globs; rendering fails without a description, reason or patterns. The sidecar gets both as `STATE_EXPORT_CLASSIFICATION`, and `overview.py` writes Exported and Ignored tables and an Unclassified list into the `herminator-state` README. Unclassified entries are never copied. `package-manifest` (output of the `package-manifest-watchdog` cron job) and the still-empty `hooks`, `plugins`, `skins` and `plans` join the allowlist; all 82 entries on the live volume are classified. New `chart/tests/state-export-overview.sh`. Chart bumped to 0.1.17. OpenSpec change [`classify-exported-state`](../openspec/changes/2026-11-08-classify-exported-state/), issue [#25](https://github.com/jangroth/herminator/issues/25).
- `chart/`: `api.telegram.org` is no longer in the default `agentVault.noProxy`, so Telegram goes through the Agent Vault proxy, which substitutes the bot token into the path (homekube spec 010 step 9). Chart bumped to 0.1.16. Part of [`agent-vault-proxy`](../openspec/changes/2026-11-08-agent-vault-proxy/) (task 1.7), issue [#20](https://github.com/jangroth/herminator/issues/20).
- `chart/`: with `agentVault` on, the `hermes` container also gets `NODE_USE_ENV_PROXY=1`, so Node's built-in `fetch` uses `HTTPS_PROXY` and `NO_PROXY`; without it Node went direct. Chart bumped to 0.1.15. Part of [`agent-vault-proxy`](../openspec/changes/2026-11-08-agent-vault-proxy/) (task 1.6), issue [#20](https://github.com/jangroth/herminator/issues/20).

### Operational

- Verified the agent-vault-proxy rollout. Chart 0.1.14 synced with the block unset and no pod restart. With the homekube-apps values set, the pod restarted, only `hermes` has `HTTPS_PROXY`, and an external `curl -v` saw issuer `CN=Infisical Agent Vault Proxy`; Dex, Aperture and Telegram (then bypassed) kept working. After 0.1.15, Node's `fetch` went through the proxy. After 0.1.16, Telegram reconnected through it: every call is logged `brokered` with the placeholder path and `"substituted":["path"]`, and a file sent to Hermes downloaded (`/file/bot…/documents/…` 200).

## 2026-11-07

### Added

- `chart/`: optional `agentVault` block for routing Hermes's HTTPS through homekube's Infisical Agent Vault proxy ([homekube spec 010](https://github.com/jangroth/homekube/blob/main/docs/specs/010-agent-vault-hermes.md)). With `agentVault.encryptedHttpsProxy` set, new `templates/agent-vault-sealedsecret.yaml` renders SealedSecret `hermes-agent-vault`, and only the `hermes` container gets `HTTPS_PROXY` from it, `NO_PROXY` (from `agentVault.noProxy`) and `CURL_CA_BUNDLE`. `agentVault.caCert` (required with it) becomes `agent-vault-ca.crt` in `hermes-config`; `build-ca-bundle` adds it to `ca-bundle.crt` and writes `node-extra.crt` for `NODE_EXTRA_CA_CERTS`. A `checksum/agent-vault` pod annotation restarts Hermes when either value changes. With the block unset, the rendered objects are unchanged. New `chart/tests/agent-vault-render.sh` checks both. Chart bumped to 0.1.14. OpenSpec change [`agent-vault-proxy`](../openspec/changes/2026-11-08-agent-vault-proxy/), issue [#20](https://github.com/jangroth/herminator/issues/20).

## 2026-11-04

### Changed

- `chart/templates/pvc.yaml`: `hermes-data` now opts in to Longhorn backups through the shared `daily` group (`recurring-job-group.longhorn.io/daily`) instead of the per-app `hermes-daily-backup` job. The schedule (`0 16 * * *`) and retention (7) stay the same. Removing `hermes-daily-backup` from homekube-apps comes after this syncs ([jangroth/homekube#69](https://github.com/jangroth/homekube/issues/69)).

## 2026-11-01

### Added

- `chart/tests/`: promtool unit tests for the state-export alert rules. `state-export-rules.sh` renders the `PrometheusRule` and runs `promtool check rules` and `promtool test rules` covering a scan block, a healthy export with no changes, recovery and missing metrics. Part of [`alert-on-state-export-failure`](../openspec/changes/2026-11-01-alert-on-state-export-failure/).

### Changed

- `README.md`: mentions the stale-export alert.
- `openspec/specs/state-export/`: a stale export raises an alert, and failure logs carry the real exit code, from archiving `alert-on-state-export-failure`.

### Operational

- Verified the alert-on-state-export-failure rollout (chart 0.1.13, `9844e0d`): ArgoCD Synced/Healthy and the new pod 4/4. Prometheus 3.14.0 scrapes `podMonitor/hermes/hermes-state-export/0` (up), and `HermesStateExportStale` and `HermesStateExportMissing` are loaded and inactive. With a 60s threshold the stale expression returned the series and with 12h it returned nothing. `absent` was empty for `hermes` and returned a series for a namespace with no metrics. `HermesStateExportMissing` was pending for about 30s on 2026-10-29 at 07:19Z, between the rule loading and the first scrape, without firing. End to end: a hand-applied test rule `HermesStateExportStaleTest` (2-minute threshold, no `for`) fired at 2026-11-01 05:04Z, Alertmanager sent it to the `telegram` receiver with no failures and the message arrived. After the rule was deleted, the alert resolved at 05:10Z.

## 2026-10-29

### Added

- `chart/`: alerting for a stale state export. The `state-export` sidecar serves `hermes_state_export_last_success_timestamp_seconds`, `…_last_run_timestamp_seconds` and `…_last_run_exit_code` on container port 9464 (new `chart/files/state-export/metrics.py`; not on any Service). New `templates/state-export-monitoring.yaml` adds a `PodMonitor` and a `PrometheusRule`: `HermesStateExportStale` fires when no run has succeeded for 12h, `HermesStateExportMissing` when the metrics have been absent for 12h, both `severity: warning` to the existing Alertmanager → Telegram route. Gated by `stateExport.alerting.enabled`; threshold `stateExport.alerting.staleAfterHours`. Chart bumped to 0.1.13. OpenSpec change [`alert-on-state-export-failure`](../openspec/changes/2026-11-01-alert-on-state-export-failure/), issue [#13](https://github.com/jangroth/herminator/issues/13).

### Changed

- `chart/`: `export.sh` exits 3 on a secret-scan finding, 4 on a scanner error and 1 on any other failure.

### Fixed

- `chart/`: the sidecar's `export failed` log line reported `exit 0` instead of the run's exit code.

## 2026-10-28

### Added

- `openspec/specs/state-overview/`: new capability spec, from archiving `hermes-state-overview`.

### Changed

- `chart/`: the state export now carries every skill under `skills/` (dot-entries such as `.hub/`, `.archive/` and `.bundled_manifest` excluded) instead of only non-bundled or modified ones, and each commit message names the Hermes image tag (`HERMES_IMAGE_TAG`). New `chart/files/state-export/overview.py` maintains `README.md` in `herminator-state` with an Overview table of skill counts by origin, cron jobs, memory files and scripts, adding a row only when a value other than the date changes. **Breaking** for readers of `herminator-state`: the first export after rollout adds about 58 bundled skills. Chart bumped to 0.1.12. OpenSpec change [`hermes-state-overview`](../openspec/changes/2026-10-28-hermes-state-overview/), issue [#12](https://github.com/jangroth/herminator/issues/12).
- `README.md`: exported state lists all skills.
- `openspec/specs/state-export/`: all skills except dot-entries are exported, and commit messages name the Hermes version, from archiving `hermes-state-overview`.

### Operational

- Verified the hermes-state-overview rollout (chart 0.1.12, `b5f0b58`): ArgoCD Synced/Healthy and the new pod 4/4 ready with `HERMES_IMAGE_TAG=v0.22.2`. The first export (`herminator-state@f1b58a6`, `export 2026-10-28T03:50:03Z (hermes v0.22.2)`) adds 334 files: the README, the 58 previously unexported bundled skills and 16 category `DESCRIPTION.md`, with no dot-entries or locks and no scan findings. Its Overview row matches the live volume: 84 skills (58 bundled, 0 modified, 25 installed, 1 created), `2 (2 enabled)` cron jobs, 2 memory files, 14 scripts. A manual `export.sh` run in the sidecar three minutes later reported no changes and created no commit; the hourly loop itself was not observed.

## 2026-10-25

### Added

- `chart/`: `state-export` sidecar that pushes allowlisted Hermes state (`config.yaml`, `SOUL.md`, `memories/`, `cron/jobs.json`, `scripts/`, job output directories, non-bundled or modified skills) hourly to the private repo `jangroth/herminator-state`. Symlinks are never followed, and a betterleaks scan (`ghcr.io/betterleaks/betterleaks`, tag `required`, pinned in `homekube-apps`) gates every commit. Script in `chart/files/state-export/`; chart bumped to 0.1.11. OpenSpec change [`export-hermes-state`](../openspec/changes/2026-10-25-export-hermes-state/), issue [#9](https://github.com/jangroth/herminator/issues/9).
- `openspec/specs/state-export/`: new capability spec, from archiving `export-hermes-state`.

### Changed

- `README.md`: status reflects the deployed chart, Renovate-managed image pins and the state export; layout lists `openspec/` and marks `docs/specs/` as legacy. Exported skills described as "not identical to their bundled copies" rather than "custom".
- `CLAUDE.md`: new OpenSpec proposals are pushed straight away as draft PRs, and their source issue gets a `## Tracking` section linking the change folder, branch and draft PR (first applied to #12/#14 and #13/#15).

### Operational

- Verified the state-export rollout: ArgoCD Synced/Healthy and all 4 containers ready. The first export (`herminator-state@3aaaaed`) holds 217 files: only allowlisted paths and 26 skills, with no secrets, databases, locks or symlinks. The Hermes container has no access to the key (file, env or API), and the sidecar's `/opt/data` mount is read-only. A failing remote is logged and retried without affecting readiness. Known issue: the failure log line reports `exit 0` instead of the real exit code.

- Generated the `hermes-state-export` deploy key: the public half was added to `jangroth/herminator-state` with write access, and the private half was sealed as `STATE_EXPORT_SSH_KEY` in `hermes-secrets`. No plaintext copy was kept.

## 2026-10-24

### Changed

- `CLAUDE.md`: working approach now points at OpenSpec (propose, apply, archive; `openspec validate --strict` before PRs); `docs/specs/` marked legacy. Todo issues must carry both `todo` and `agent-safe`.
- `CLAUDE.md`: `DECISIONS.md` now holds only decisions that live outside a single OpenSpec change; decisions within a change stay in its `design.md`. OpenSpec proposals link their source issue, and archive PRs close it.

## 2026-10-21

### Added

- OpenSpec (`openspec/`, `@fission-ai/openspec` 1.14.3) initialised for Claude Code; first change `pin-hermes-image-via-renovate`. Existing `docs/specs/` and `CLAUDE.md` workflow left in place for now.

### Changed

- `chart/`: `image.tag` and `tailscale.tag` are now empty by default and `required` in `deployment.yaml`; `appVersion: latest` dropped; chart bumped to 0.1.10. The pins live in `homekube-apps` (jangroth/homekube-apps#91), where Renovate tracks them. See [DECISIONS.md #012](../decisions/DECISIONS.md#012).
- `local/docker-compose.yml`: image pinned to `v0.22.2`.

### Operational

- Rolled out Hermes v0.22.2 and Tailscale 1.104.2 (previously v0.20.4 and 1.104.1 from cached `latest`) via homekube-apps#91. Verified: ArgoCD Synced/Healthy, pod 3/3, Telegram connected, Dex gate active, dashboard LLM reply confirmed. Restore point was the 2026-10-20 16:00 UTC Longhorn backup.

### Decisions

- [012](../decisions/DECISIONS.md#012) — image versions pinned in homekube-apps and bumped by Renovate.

## 2026-08-22

### Fixed

- `chart/templates/deployment.yaml`: Telegram plugin failed every connection with `CERTIFICATE_VERIFY_FAILED` — Decision #008's `SSL_CERT_FILE`/`REQUESTS_CA_BUNDLE` (set for Dex's OIDC back-channel) fully replace, rather than extend, Python's default CA trust store, so the Python side of hermes trusted only `homekube-ca` and rejected Telegram's real certificate. Added a `build-ca-bundle` init container that concatenates the image's system CA bundle with `homekube-ca.crt` onto a new `emptyDir`, and re-pointed those two vars at the combined file; `NODE_EXTRA_CA_CERTS` (additive, not the culprit) is unchanged. See [DECISIONS.md #010](../decisions/DECISIONS.md#010), [#2](https://github.com/jangroth/herminator/issues/2). Bumps chart to 0.1.9.

- `DECISIONS.md` [007](../decisions/DECISIONS.md#007) and `docs/specs/001-deploy-hermes-to-homekube.md`: both still described the dashboard as loopback-bound (`127.0.0.1`), the original Constraint B fix. That was reversed live on 2026-08-19 (chart 0.1.5, `herminator@cd67b75`) — loopback binding made hermes disable its own Dex OAuth gate, the opposite of the intent — but the reversal only ever landed in `CHANGELOG.md`, never back-filled into the decision log or spec. Amended both so a future reader doesn't trust the stale claim.

### Operational

- Walked and verified all 11 acceptance criteria in [Spec 001](../specs/001-deploy-hermes-to-homekube.md) against the live cluster: pods 3/3 Running, ArgoCD Synced/Healthy, no basic auth, shields-up confirmed by direct connection test from another tailnet device, PVC persisted across 8 rollouts, Recreate strategy holding, Tailscale sidecar reachable to Aperture with real LLM traffic and no orphaned devices, no plaintext credentials in git. Spec closed as Done. Noted an out-of-scope Telegram-plugin TLS issue (its egress incorrectly validates against `homekube-ca`, [#2](https://github.com/jangroth/herminator/issues/2)) as a follow-up candidate.

## 2026-08-21

### Fixed

- `chart/templates/deployment.yaml`: 0.1.7 rollout served a 502 — a 0-byte `config.yaml` stub already existed on the PVC (hidden under the old `subPath` mount), the init container's `[ -f ]` guard skipped seeding, and hermes fail-closed refused the `0.0.0.0` bind with an empty config (no OAuth provider). Guard changed to `[ -s ]` (seed when missing *or* empty). Bumps chart to 0.1.8.

- `chart/templates/deployment.yaml`: "Failed to save model assignment" — `POST /api/model/set` hit `OSError: Read-only file system` because `config.yaml` was a ConfigMap `subPath` mount, immutable while hermes rewrites its config at runtime. Replaced with a `seed-config` init container that copies the ConfigMap onto the PVC only when absent; the runtime owns the file after that. See [DECISIONS.md #009](../decisions/DECISIONS.md#009). Bumps chart to 0.1.7.

- `chart/templates/deployment.yaml`: VIP unreachable from any tailnet-sourced client (browser/curl on darth timed out; Wi-Fi clients unaffected) — once 0.1.4 got the tailscale sidecar healthy, its policy routing (`from all lookup 52`) sent the pod's replies to `100.x` client IPs out the sidecar's own `tailscale0` instead of back via Cilium, breaking the handshake asymmetrically. Added a `postStart` hook on the sidecar: `ip rule add pref 5000 from <podCidr> lookup main`, so pod-sourced (DNATed service) replies return via eth0 while sidecar-sourced Aperture traffic keeps using table 52. Verified live: VIP 302s from darth in 0.2s, Aperture still 200. Bumps chart to 0.1.6.

- `chart/templates/deployment.yaml` + `configmap.yaml`: dashboard served with auth disabled (`__HERMES_AUTH_REQUIRED__=false`) and chat WS reconnect-looped with code 1006 — the loopback bind (`HERMES_DASHBOARD_HOST=127.0.0.1`) made hermes classify itself as local/trusted, disabling the Dex OAuth gate and applying loopback-only WS Origin rules that rejected the browser (`origin_mismatch`). Bound the dashboard to `0.0.0.0` so the gate engages (Decision 001), reverted the 0.1.2 Host pinning (unneeded on a non-loopback bind), and added the missing nginx WS upgrade headers. Bumps chart to 0.1.5.

## 2026-08-19

### Fixed

- `chart/templates/deployment.yaml`: hermes container used `command: ["gateway", "run"]`, which replaces the image's ENTRYPOINT and crashlooped with `exec: "gateway": executable file not found in $PATH`. Changed to `args:`, keeping the image's own entrypoint dispatcher intact. Bumps chart to 0.1.1.
- `chart/templates/configmap.yaml`: nginx forwarded the external Host header (`192.168.86.246`) straight through to the loopback-bound dashboard, which rejected it with "Invalid Host header" — the dashboard's DNS-rebinding guard requires Host to match `HERMES_DASHBOARD_HOST`/`PORT` (`127.0.0.1:9119`). Pinned `proxy_set_header Host 127.0.0.1:9119;`, moved the original host to `X-Forwarded-Host`. Bumps chart to 0.1.2.
- `chart/values.yaml`: tailscale sidecar crashlooped with `invalid key: API key does not exist` — the sealed `TS_AUTHKEY` didn't match any key in the tailnet's admin console. Resealed the correct key. Bumps chart to 0.1.3.
- `chart/values.yaml`: 0.1.3's reseal didn't fix it — the plaintext resealed decrypted to the same already-invalid key (confirmed via unchanged Secret `resourceVersion`). Revoked it and resealed a genuinely new key. Bumps chart to 0.1.4.

## 2026-08-18

### Added

- Generated `API_SERVER_KEY` (real value, `openssl rand -base64 32`) and sealed it into `chart/templates/sealedsecret.yaml` via `kubeseal --raw`, namespace `hermes`, name `hermes-secrets` — replaces `values.yaml`'s empty `sealedSecret.encryptedApiServerKey` placeholder.

### Operational

- Minted a reusable, tagged (`tag:hermes`), non-ephemeral Tailscale auth key for the hermes sidecar via the Tailscale admin console. Sealed the same way as `API_SERVER_KEY` (`sealedSecret.encryptedTsAuthKey`); plaintext never touched disk or was committed. Chart re-linted clean with both ciphertexts in place. Spec 001 rollout step 5 done — next is pushing this repo (step 6) before touching `homekube-apps`.

## 2026-08-17

### Added

- `chart/` — Helm chart implementing Spec 001: `Chart.yaml`, `values.yaml`, and templates for the PVC, ConfigMap (hermes `config.yaml`, `homekube-ca.crt`, nginx config), SealedSecret shape, ServiceAccount/Role/RoleBinding + pre-created tailscale state Secret, cert-manager `Certificate`, three-container `Deployment` (hermes/nginx/tailscale), and split LoadBalancer (443) / ClusterIP (8642) Services. Validated with `helm lint` and `helm template` + `kubectl apply --dry-run=client` against the live cluster's API schema — no live resources created.

### Fixed

- Spec 001's Constraint C (how hermes trusts `homekube-ca`) resolved as "mount the CA cert + CA-bundle env vars" — see [DECISIONS.md #008](../decisions/DECISIONS.md#008).
- Spec 001's assumption of a shared Dex client secret (Decision 2, `templates/secret.yaml`) was wrong: hermes's self-hosted OIDC is a public PKCE client with no client secret. Removed the plain-Secret template; see [DECISIONS.md #002 amendment](../decisions/DECISIONS.md#002--dex-client-secret-is-a-plain-shared-string-not-sealed-2026-08-14).
- `templates/service.yaml`'s single-Service design (from the spec's Approach table) couldn't actually keep the gateway internal-only — a `LoadBalancer`-type Service exposes every port it lists on the external VIP. Split into two Services: `hermes` (LoadBalancer, 443 only) and `hermes-gateway` (ClusterIP, 8642).
- Tailscale sidecar's state-persistence env var corrected from the spec's `TS_STATE=kube:<secret-name>` to the actually-documented `TS_KUBE_SECRET=<secret-name>` (confirmed against Tailscale's own Docker parameter reference).

### Decisions

- [008](../decisions/DECISIONS.md#008) hermes trusts `homekube-ca` via a mounted CA cert + CA-bundle env vars.

## 2026-08-16

### Changed

- `docs/specs/001-deploy-hermes-to-homekube.md` — review pass against the live cluster. Added a "Verified against the live cluster" table (VIP availability, Dex issuer/TLS, CoreDNS behaviour, sealed-secrets location, StorageClass reclaim policy, upstream issue #42780 confirmed real but closed) and a "Constraints discovered in review" section covering three implementation blockers.
- Spec scope additions: `hostAliases` for Aperture name resolution, `TS_EXTRA_ARGS=--shields-up` and loopback-bound dashboard, `strategy: Recreate` with `replicas: 1`, PVC retention annotations (`helm.sh/resource-policy: keep` + `Prune=false`), a real generated `API_SERVER_KEY`, and `ignoreDifferences` for the tailscale state Secret.
- Spec corrections: Dex issuer is `https://pi0.taild13083.ts.net/dex`, not an IP; sealed-secrets runs in `kube-system`; `Chart.yaml` version must be valid SemVer; rollout order fixed so the chart is pushed before the ArgoCD Application exists.

### Fixed

- Spec second pass (spec-consistency review, same day): resolved the `API_SERVER_KEY` contradiction (was in the plain `Secret` *and* `values.yaml` while acceptance required it sealed — now sealed alongside the Tailscale auth key); tailscale state Secret now templated empty in the chart, since RBAC `resourceNames` cannot constrain `create` and the previous "tailscaled creates it under a scoped Role" design could never work; probes moved off the loopback-bound `:9119` (kubelet probes the pod IP) to `:8642`/`:443`; `TS_USERSPACE=false` made explicit and `--accept-routes` explicitly forbidden on the sidecar; Tailscale auth key pinned to reusable/tagged/non-ephemeral; Grafana-style plaintext back channel flagged as likely unavailable for Constraint C; hermes's OIDC callback path flagged as unverified before the Dex `redirectURIs` entry lands.
- `DECISIONS.md` [007](../decisions/DECISIONS.md#007) amended a second time — its scoped-Role state-Secret design was unimplementable (`resourceNames` vs `create`), and `TS_USERSPACE=false` / no-`--accept-routes` made explicit. Decision stands.
- `DECISIONS.md` [007](../decisions/DECISIONS.md#007) amended — its rationale claimed the Tailscale sidecar provides MagicDNS resolution. Verified false: the sidecar shares the network namespace but not `/etc/resolv.conf`. Decision stands; the gap is closed chart-side with `hostAliases`.

## 2026-08-14

### Added

- Repo scaffolding: `CLAUDE.md` (working approach), `DECISIONS.md`, this changelog.
- `docs/specs/001-deploy-hermes-to-homekube.md` — draft spec for deploying Hermes Agent onto the homekube Raspberry Pi cluster as a Helm chart, Dex-authenticated, Cilium-VIP/Tailscale-reachable.
- Spec updated: LLM connectivity via Aperture by Tailscale, reached through a Tailscale sidecar in the hermes pod; Tailscale auth key sealed via sealed-secrets.

### Decisions

- [001](../decisions/DECISIONS.md#001) Dashboard auth via Dex-federated self-hosted OIDC, not basic auth.
- [002](../decisions/DECISIONS.md#002) Dex client secret as a plain shared string, not sealed.
- [003](../decisions/DECISIONS.md#003) Helm chart as the manifest format.
- [004](../decisions/DECISIONS.md#004) Exposure via Cilium LB-IPAM VIP over the existing Tailscale subnet route.
- [005](../decisions/DECISIONS.md#005) Fresh Longhorn PVC, no data migration.
- [006](../decisions/DECISIONS.md#006) Issues tracked in this repo, not the shared homekube tracker.
- [007](../decisions/DECISIONS.md#007) hermes reaches Aperture via a Tailscale sidecar in its own pod, not cluster-wide egress.
