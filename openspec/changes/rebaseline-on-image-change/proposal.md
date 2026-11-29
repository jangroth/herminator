# Proposal

Source issue: [#36](https://github.com/jangroth/herminator/issues/36)

## Why

The `package-manifest-watchdog` cron job compares installed packages against `baseline.json`, a snapshot taken once on 2026-11-08 from the `v0.22.2` image. When Renovate bumped Hermes to `v0.23.4` (homekube-apps `06d70fc`, 25 Nov), the watchdog reported `tmux`, `libevent-core-2.1-7t64` and `libjemalloc2` as drift every day from 25 to 29 Nov. All three ship in the new image. The alert asked for them to go into `manifest.jsonl`, which is meant to list packages installed at runtime that still need baking into an image, so following it would have recorded them wrongly. Every image bump that adds packages will raise the same false alert.

## What Changes

- The baseline records the Hermes version it was taken from (`meta.hermes_version`, from `hermes --version`).
- When the running version differs from the baseline's, the watchdog:
  - saves the old baseline as `baseline.<old-version>.json`;
  - retakes the domains the image provides (`apt`, `npm_global`) and keeps the ones that live on the volume (`python_pm_env`, `pm_tools`);
  - sends one "image changed, baseline retaken" message listing added and removed packages, plus upgrade counts;
  - flags packages logged in `manifest.jsonl` that the new image now provides.
- Drift checks then run against the new baseline, so drift on the volume-resident domains is still reported on the same run.
- The apt inventory counts only installed packages. Removed packages whose config files remain (`config-files` status) no longer count.
- The script stays on the volume at `/opt/data/scripts/package_manifest_watchdog.py`, owned by Hermes and versioned in `herminator-state` through the state export. This repo gains a spec for the watchdog's behaviour, not the script.
- Out of scope:
  - moving the script into the chart;
  - alerting on watchdog failure;
  - recording the image digest (the version string is enough, because Renovate pins tags and a same-tag rebuild is unlikely).

## Capabilities

### New Capabilities
- `package-drift-detection`: how the Hermes runtime detects packages installed outside the image, including baseline lifecycle across image changes.

### Modified Capabilities
None.

## Impact

- `/opt/data/scripts/package_manifest_watchdog.py` on the Hermes PVC: the image-change handling and the installed-only apt filter.
- `/opt/data/package-manifest/README.md` on the PVC: the baseline is no longer described as a one-time snapshot.
- `/opt/data/package-manifest/baseline.json` on the PVC: gains `meta.hermes_version`.
- `jangroth/herminator-state`: the next export commits the changed script and README.
- This repo: the new spec, plus `CHANGELOG.md` and `DECISIONS.md` entries (the script stays Hermes-owned on the volume).
- No chart change, so no chart version bump.
