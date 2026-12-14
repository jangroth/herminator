# What Hermes installs at runtime persists only because $HOME is on the volume

The chart does nothing to persist what Hermes installs while working (`pip install --user`, `npm install -g`, `gh auth login`). It persists because the image puts `$HOME` at `/opt/data/home`, on the volume, and everything outside `/opt/data` is reset on each rollout. This was observed, not set by the chart, so an image that moves `$HOME` would silently lose those installs. Hermes has no root, so system-level installs can't happen; if they ever can, bake them into the image or an init container.

Replaces [Decision 011](../archive/decisions/DECISIONS.md).
