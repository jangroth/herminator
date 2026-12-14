# Scripts Hermes writes for its own cron jobs stay on the volume

Scripts Hermes writes for its own cron jobs, such as `package_manifest_watchdog.py`, stay Hermes-owned under `/opt/data/scripts/`, versioned only through the state export, not shipped from the chart. Fixes are made in place on the volume. Shipping them as a read-only ConfigMap would add PR review, tests and reproducibility, but Hermes could no longer adapt its own jobs, and for a learning deployment that isn't worth it.

## Consequences

- No review or test coverage; Hermes can overwrite a fix, which shows only as a diff in `herminator-state`.
- A lost volume loses the scripts with everything else; the Longhorn backup is the recovery path.

Replaces [Decision 013](../archive/decisions/DECISIONS.md).
