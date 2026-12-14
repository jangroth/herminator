# config.yaml is seeded once, then owned by Hermes

Hermes rewrites its own `config.yaml` (for example when a model is set in the dashboard), which a read-only ConfigMap mount breaks with `EROFS`. The `seed-config` init container copies the chart's `config.yaml` onto the volume only when none exists; from then on the running Hermes owns it. Chart changes to `config.yaml` therefore don't reach a running instance: edit the file in the pod, or delete it and restart to re-seed, losing runtime edits. A boot-time merge was rejected for its per-key ambiguity.

Replaces [Decision 009](../archive/decisions/DECISIONS.md).
