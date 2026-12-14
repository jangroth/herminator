# The dashboard authenticates through Dex, behind an nginx TLS sidecar

The Hermes dashboard uses its built-in self-hosted OIDC mode, federated to homekube's Dex as a public PKCE client (no client secret), instead of HTTP basic auth or an oauth2-proxy layer. Hermes doesn't terminate TLS and homekube has no ingress controller, so an nginx sidecar terminates TLS with a `homekube-ca` certificate, matching the cluster's HTTPS-only posture for Dex clients. The dashboard binds `0.0.0.0`: a loopback bind makes Hermes switch its OAuth gate off.

Replaces [Decisions 001 and 002](../archive/decisions/DECISIONS.md).
