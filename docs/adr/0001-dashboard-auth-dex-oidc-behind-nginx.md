# The Hermes web UI authenticates through Dex, behind an nginx TLS sidecar

The web UI (the gateway-served Webapp since Hermes v1.0 replaced the standalone dashboard) uses Hermes's built-in self-hosted OIDC sign-in, federated to homekube's Dex as a public PKCE client (no client secret), instead of HTTP basic auth or an oauth2-proxy layer. Hermes doesn't terminate TLS and homekube has no ingress controller, so an nginx sidecar terminates TLS with a `homekube-ca` certificate, matching the cluster's HTTPS-only posture for Dex clients. The Webapp binds `0.0.0.0`: a loopback bind makes Hermes switch its sign-in gate off.

Replaces [Decisions 001 and 002](../archive/decisions/DECISIONS.md).
