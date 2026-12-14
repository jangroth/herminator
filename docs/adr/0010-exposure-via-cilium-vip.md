# Hermes is exposed on a Cilium LB-IPAM VIP, reached over the existing Tailscale subnet route

The `hermes` Service is a `LoadBalancer` that takes `192.168.86.246` from homekube's Cilium LB-IPAM pool, the same way Homepage, Grafana, Longhorn and Dex are exposed. The Pi nodes already advertise the pool's `192.168.86.240/28` subnet route to the tailnet, so the VIP is reachable from any tailnet device without new components. We rejected the Tailscale Kubernetes operator and an ingress controller (homekube has none) because both add cluster-wide moving parts for a single app.

## Consequences

- A `LoadBalancer` Service exposes every port it lists on the VIP, so it carries only nginx's 443. The gateway (8642) is in a separate `ClusterIP` Service.
- The Tailscale sidecar from [ADR-0003 (Aperture via Tailscale sidecar)](0003-aperture-via-tailscale-sidecar.md) is for outbound access to Aperture only, not for exposure.

Replaces [Decision 004](../archive/decisions/DECISIONS.md).
