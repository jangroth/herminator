# Tasks

## 1. Script change and test

- [x] 1.1 Back up the live script as `/opt/data/scripts/package_manifest_watchdog.py.bak-<date>`, owned by `hermes`. Verify the backup is byte-identical to the live file (`cmp`).
- [x] 1.2 Start from the scratchpad draft and finish the script change for every requirement in `specs/package-drift-detection/spec.md`:
  - the `PACKAGE_MANIFEST_DIR` override
  - the installed-only apt filter
  - `hermes --version` detection
  - archive, rebaseline and image-change report
  - logged packages now in the image
  - drift checked after the rebaseline

  Verify that `python3 -m py_compile` passes and that the diff against the live script touches only these areas.
- [x] 1.3 Test in the pod against a fresh `mktemp -d` copy of `package-manifest/`. Its baseline is `baseline.v0.22.2.json` with `meta.hermes_version: v0.22.2`, and `manifest.jsonl` logs an apt install of `tmux`. Verify that:
  - run 1 prints one image change report: `v0.22.2 → v0.23.4`, `+ tmux`, `tmux` named as now in the image, `baseline.v0.22.2.json` archived;
  - run 2 prints nothing;
  - the retaken baseline has `hermes_version: v0.23.4` and the Python env and pm tools sections unchanged.
- [x] 1.4 Test in the same kind of temp copy that:
  - an unknown version (`hermes` stubbed out on `PATH`, or the version lookup forced to fail) leaves `baseline.json` byte-identical;
  - an existing `baseline.v0.22.2.json` is not overwritten by a second rebaseline from `v0.22.2`;
  - with the image changed, a Python env package not in the baseline is still reported as drift on the same run.

## 2. Install on the volume

- [x] 2.1 Migrate the live `baseline.json` `meta`: set `hermes_version` to `v0.23.4` and drop `image_digest`. Leave the file owned by `hermes`. Verify the apt and npm lists are unchanged (`diff` of the sorted lists against the file before the edit).
- [x] 2.2 Install the new script at `/opt/data/scripts/package_manifest_watchdog.py`, owned by `hermes` and keeping the old mode. Verify one manual run against the live directory as the `hermes` user prints nothing and leaves `baseline.json` unchanged.
- [x] 2.3 Update `/opt/data/package-manifest/README.md`: `baseline.json` is per image version (not one-time), with `meta.hermes_version`, `baseline.<version>.json` archives, and the rebaseline behaviour. Verify the README's `baseline.json` section matches the spec.

## 3. Records

- [x] 3.1 Add a `DECISIONS.md` entry, numbered one above the current highest, for keeping Hermes-written scripts on the volume rather than in the chart, using the reasoning in design.md. Verify it is the first entry in the file.
- [x] 3.2 Add a `CHANGELOG.md` entry for 2026-11-29 (or the apply date), linking this change and #36 (package manifest watchdog reports image-bump packages as drift). It covers the 29 Nov baseline retaken by hand and the watchdog change, plus a Decisions link. Verify that `openspec validate rebaseline-on-image-change --strict` passes.

## 4. Rollout check

- [x] 4.1 After the next 02:00 UTC run, verify that `/opt/data/cron/output/d5cfc8fed5fc/` holds a silent run (`Status: silent`), and that the next state export committed the new script and README to `herminator-state`. Done early: `hermes cron run d5cfc8fed5fc` ran it through the scheduler at 2026-11-29 04:33 UTC, silent (`2026-11-29_04-33-34.md`). `herminator-state` `02f5c74` (05:04 UTC) has the script, its backup, the README and the baseline.

## Workflow follow-up

- Archive the change with `/opsx:archive` once 4.1 holds. The archive PR closes #36.
