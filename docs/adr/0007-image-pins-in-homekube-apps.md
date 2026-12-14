# Image versions are pinned in homekube-apps and bumped by Renovate

The Hermes and Tailscale tags are pinned in the `hermes` Application's `helm.valuesObject` in `homekube-apps`, where Renovate already runs, and updated by a regex custom manager limited to plain `vX.Y.Z` tags (the built-in `argocd` manager doesn't read `valuesObject`). The chart has no default tag: `image.tag` and `tailscale.tag` are `required`, so a missing pin fails the render. Floating on `latest` with `IfNotPresent` left each node running whatever it last cached.

## Consequences

- Rolling back a bump that migrated state on the volume means a Longhorn restore, not a revert.
- Digest pinning was tried and proposed nothing with the custom manager; deferred.

Replaces [Decision 012](../archive/decisions/DECISIONS.md).
