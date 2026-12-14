# Python TLS clients trust a combined CA bundle, Node gets homekube-ca alone

`SSL_CERT_FILE` and `REQUESTS_CA_BUNDLE` replace the system trust store rather than extend it, so pointing them at `homekube-ca` alone broke every public HTTPS call (Telegram, #2 (Telegram CA failure)). A `build-ca-bundle` init container concatenates the image's system bundle with `homekube-ca` (and the Agent Vault CA when set), and both variables point at that. `NODE_EXTRA_CA_CERTS` is additive, so it gets only the extra CAs. Hermes has no native custom-CA setting.

## Considered Options

- **Set only the variable each plugin needs**: breaks again with the next plugin on a different HTTP stack.
- **Ship the system bundle in the ConfigMap**: drifts from the image's own store on a base-image bump.

Replaces [Decisions 008 and 010](../archive/decisions/DECISIONS.md).
