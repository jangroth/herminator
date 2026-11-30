# Design

## Context

- **The job:** `package-manifest-watchdog` (job `d5cfc8fed5fc` in `/opt/data/cron/jobs.json`) is a `no_agent` job that runs `/opt/data/scripts/package_manifest_watchdog.py` every day at 02:00 UTC. Any stdout goes to Telegram, and an empty stdout sends nothing. Hermes wrote both the script and `/opt/data/package-manifest/README.md` on 2026-11-08. Neither is in this repo. The state export copies `scripts/` and `package-manifest/` to `herminator-state`.
- **Domains:** the script checks four domains against `baseline.json`:
  - apt (`dpkg-query`)
  - global npm (`npm ls -g`)
  - the pm Python env (`/opt/data/lazy-packages/*.dist-info`)
  - pm tools (`hermes pm doctor`)

  Of these, apt and npm come from the image's root filesystem, which every `Recreate` rollout replaces (DECISIONS.md #011). The Python env and pm tools live on the PVC and survive a rollout.
- **Current baseline:** on 2026-11-29 I retook `baseline.json` by hand for `v0.23.4`. I kept the previous one as `baseline.v0.22.2.json`. Its `meta` has `image` and `image_digest` but no `hermes_version`.
- **Version source:** `hermes --version` prints `Hermes Agent v0.23.4 (2026.9.24) · upstream 8fc03744`, and the image tag matches it.
- **Draft:** a draft of the changed script is in the session scratchpad, written before this proposal and not deployed.

## Goals / Non-Goals

**Goals:**
- Keep the change inside the existing script. The job definition in `jobs.json` stays as it is.
- Make the script testable against a copy of the manifest directory without touching the live one.

**Non-Goals:**
- Making the script reproducible from this repo.
- Detecting runtime installs that happened between a rollout and the next run (see Risks).
- Changing how `effective.json` is derived.

## Decisions

### The script stays on the volume
- **Chosen:** the script stays Hermes-owned at `/opt/data/scripts/`, versioned through `herminator-state`.
- **Alternative:** ship it from `chart/files/` as a read-only ConfigMap mount. That would give PR review, `chart/tests` coverage and reproducibility on a fresh volume, but Hermes could no longer adapt its own job, and the chart would own one of Hermes's cron jobs.
- **Why:** Hermes is a learning deployment, so lightweight beats reproducible here, and the export already keeps history. Decided with the user on 2026-11-29. Recorded in `DECISIONS.md`, because this choice will matter again for other Hermes-written scripts.

### Identify the image by `hermes --version`
- **Alternatives:**
  - **Chart env var** with `.Values.image.tag`: this needs a chart change and couples the script to the chart.
  - **Image digest:** the Downward API can't expose it, and reading it from inside the container isn't possible without the Kubernetes API.
- **Why:** the version string needs no chart change, and Renovate only pins plain `vX.Y.Z` tags (spec `image-version-pinning`).
- **Gap:** a rebuild under the same tag goes undetected. That is acceptable.
- **No version found:** the script changes nothing and behaves as today.

### On a version change, retake only the image-provided domains
- **What's retaken:** apt and npm are rebuilt from the running system. The Python env and pm tools are copied over, because a rollout doesn't reset them, and retaking them would hide real installs on the volume.
- **Order:** the rebaseline runs before the drift check, so one run delivers a single message holding the image-change section and any remaining drift.

### Archive, don't overwrite
- **Naming:** the previous baseline is written to `baseline.<old-version>.json`. If an archive with that name already exists, it is kept. That happens when a rollback returns to a version already seen.
- **No version recorded:** a baseline without `hermes_version` is archived as `baseline.unknown.json`.
- **Atomic write:** the new baseline is written to a temp file and renamed into place, so a crash mid-write can't leave a truncated `baseline.json`.

### Make the manifest directory overridable
- **What:** `PACKAGE_MANIFEST_DIR` overrides `/opt/data/package-manifest`, so the script can be run against a temporary copy during testing.
- **Scope:** the cron job doesn't set it.

### Migrate the hand-made baseline instead of forcing a rebaseline
- **What:** apply sets `meta.hermes_version: v0.23.4` on the current baseline and drops `image_digest`, which nothing maintains.
- **Why:** without this, the first run would archive the hand-made baseline as `baseline.unknown.json` and send an image-change message for a change that has already been handled.

## Risks / Trade-offs

- **[Runtime installs absorbed]** An apt or npm install made between a rollout and the next 02:00 run becomes part of the new baseline silently. → The image change report lists every added package, so a non-image package stands out. hermes runs as uid 1000 without `sudo` (DECISIONS.md #011), so runtime apt installs are not expected anyway.
- **[Hermes edits the script again]** Hermes owns the file and could overwrite the change. → The export to `herminator-state` shows any later edit. The spec states the expected behaviour to check it against.
- **[Archives build up]** One small file (about 13K) per image version. → No pruning for now. Revisit if `package-manifest/` grows noticeably.
- **[Version format changes upstream]** If `hermes --version` changes its output, the script falls back to never rebaselining, which is today's behaviour. → The false-alert symptom would come back and is easy to recognise.

## Migration Plan

1. Back up the live script as `package_manifest_watchdog.py.bak-2026-11-29` on the volume.
2. Test the new script with `PACKAGE_MANIFEST_DIR` pointing at a fresh temp copy, with its baseline set back to `v0.22.2`. Expect one image change report, then a silent second run.
3. Install the script, migrate `baseline.json`'s `meta`, and update `package-manifest/README.md`.
4. Run it once against the live directory and expect no output. Check the next 02:00 UTC run (13:00 AEDT) is silent.
5. Rollback: copy the `.bak` file back. The `hermes_version` field in the baseline does no harm to the old script.
