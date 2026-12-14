# package-drift-detection Specification

## Purpose
Detects packages installed in the Hermes runtime outside the image, so they can be recorded and later baked into an image, without raising false alerts for packages the image itself provides.

## Requirements

### Requirement: Drift is reported against the current image's baseline
The watchdog SHALL report a package as drift only when it is installed but neither in the baseline for the running image nor logged in `manifest.jsonl`. With no drift and no image change, a run SHALL produce no output, so nothing is delivered.

#### Scenario: Package installed at runtime and not logged
- **WHEN** an apt, npm, Python env or pm tool package is installed that the baseline does not list and `manifest.jsonl` does not log
- **THEN** the run reports it as drift, naming its domain, package and version

#### Scenario: Nothing changed
- **WHEN** every installed package is in the baseline or logged in `manifest.jsonl`, and the image is unchanged
- **THEN** the run produces no output

### Requirement: Baseline records the image it was taken from
The baseline SHALL record the Hermes version of the image it was taken from, as reported by `hermes --version`.

#### Scenario: Baseline inspected
- **WHEN** an operator reads `baseline.json`
- **THEN** `meta.hermes_version` names the Hermes version, e.g. `v0.23.4`

### Requirement: Image change retakes the image-provided baseline
When the running Hermes version differs from the baseline's, the watchdog SHALL retake the image-provided domains (apt, global npm) from the running system before checking for drift. It SHALL carry the volume-resident domains (Python env, pm tools) over unchanged.

#### Scenario: Image bump adds packages
- **WHEN** the image moves from `v0.22.2` to `v0.23.4` and the new image ships `tmux`
- **THEN** the run does not report `tmux` as drift, and the new baseline lists it with `meta.hermes_version` `v0.23.4`

#### Scenario: Volume-resident drift on the same run
- **WHEN** the image changed and a Python env package not in the baseline or `manifest.jsonl` is installed
- **THEN** the same run still reports that package as drift

#### Scenario: Version cannot be determined
- **WHEN** `hermes --version` gives no recognisable version
- **THEN** the baseline is left unchanged and drift is checked against it as before

### Requirement: Previous baseline is kept
Before retaking the baseline, the watchdog SHALL save the previous one as `baseline.<old-version>.json`, and SHALL NOT overwrite an existing file of that name.

#### Scenario: Rebaseline after a bump
- **WHEN** the baseline is retaken after a move from `v0.22.2`
- **THEN** `baseline.v0.22.2.json` holds the previous baseline unchanged

### Requirement: Image change is reported once
A run that retakes the baseline SHALL report the image change once, with the old and new versions and, per image-provided domain, packages added and removed and the number upgraded. It SHALL also name packages logged in `manifest.jsonl` that the new image now provides. Later runs on the same image SHALL NOT repeat it.

#### Scenario: Report on the rebaselining run
- **WHEN** a run retakes the baseline
- **THEN** its output states `v0.22.2 → v0.23.4`, lists added packages such as `tmux`, and names the archived baseline file

#### Scenario: Next run on the same image
- **WHEN** the following run finds the same Hermes version and no drift
- **THEN** it produces no output

#### Scenario: Logged package now in the image
- **WHEN** `manifest.jsonl` logs an apt install of a package the new image now provides
- **THEN** the image change report names that package as now provided by the image

### Requirement: Only installed apt packages count
The apt inventory SHALL include only packages in dpkg's `installed` state. Packages that were removed but keep their config files SHALL NOT count as installed.

#### Scenario: Removed package with leftover config
- **WHEN** a package is in dpkg's `config-files` state
- **THEN** it is neither reported as drift nor written into a retaken baseline
