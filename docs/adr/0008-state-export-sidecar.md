# Hermes's state is exported by a sidecar that Hermes can't steer

The export of Hermes's readable state to `herminator-state` runs as a sidecar in the Hermes pod, not a CronJob (the volume is ReadWriteOnce) and not a Hermes cron script (Hermes would hold the push key). The deploy key is mounted only into the sidecar, which mounts the volume read-only. Because Hermes writes everything the sidecar reads, symlinks are never followed, only allowlisted paths are copied, and a betterleaks scan of the staged tree, with provider validation off so no secret leaves the pod, gates every push.

Replaces the `export-hermes-state` change's [design](../archive/openspec/changes/2026-10-25-export-hermes-state/design.md).
