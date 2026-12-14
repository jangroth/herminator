# Hermes reaches Aperture through a Tailscale sidecar in its own pod

Pods have no route or DNS to tailnet peers (homekube keeps pod DNS on public resolvers and `tailscale0` only for inbound VIP traffic), and changing that cluster-wide risks the shared VIP path. So the Hermes pod gets its own tailnet node: a kernel-mode `tailscale` sidecar (`TS_USERSPACE=false`, `NET_ADMIN`), with Aperture's name pinned in `hostAliases` because the sidecar shares routes but not `/etc/resolv.conf`. Its state lives in a pre-created Secret, since RBAC can't scope `create` by name.

## Consequences

- The sidecar makes the pod reachable from the tailnet, bypassing nginx and Dex. `--shields-up` blocks that, and must stay.
- `--accept-routes` must never be set: it would send in-pod traffic to the VIPs out over the tailnet.

Replaces [Decision 007](../archive/decisions/DECISIONS.md).
