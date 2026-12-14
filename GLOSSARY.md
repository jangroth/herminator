# herminator

Packaging and running Hermes Agent on the homekube cluster, and keeping a reviewable record of what Hermes does to itself.

## Deployment

**Hermes**:
The Hermes Agent instance this repo deploys: one long-running assistant with its own volume.
_Avoid_: the agent, the bot

**Aperture**:
The tailnet's AI gateway, through which Hermes reaches every LLM.
_Avoid_: the LLM proxy

**Agent Vault**:
homekube's credential-brokering proxy, which attaches real API credentials to Hermes's outbound requests so Hermes never holds them.
_Avoid_: the proxy (ambiguous with Aperture)

**Volume**:
Hermes's persistent data at `/opt/data`, the only state that survives a rollout.
_Avoid_: PVC, disk

## State export

**State export**:
The periodic, one-way copy of Hermes's readable state from the volume to `herminator-state`.
_Avoid_: backup, sync

**Entry**:
A top-level name on the volume, which the state export classifies as exported, ignored or unclassified.

**Exported entry**:
An entry on the allowlist, copied by the state export.

**Ignored entry**:
An entry deliberately left out, with a stated reason.

**Unclassified entry**:
An entry on neither list; it isn't exported until someone classifies it.

**Bundled skill**:
A skill identical to the copy the image ships.

**Modified skill**:
A skill the image ships that differs on the volume.

**Installed skill**:
A skill Hermes installed that the image doesn't ship.

**Created skill**:
A skill Hermes wrote itself.

## Package drift

**Package manifest**:
Hermes's own record of the packages it installs at runtime, kept on the volume.

**Baseline**:
The packages the running image provides, recorded against that image's Hermes version.

**Drift**:
A package installed but neither in the baseline nor logged in the package manifest.
_Avoid_: unknown package

**Rebaseline**:
Retaking the baseline after the image changes, keeping the previous one.
