# credential-brokering Specification

## Purpose
Hermes reaches external HTTPS APIs through the Agent Vault proxy, which attaches real credentials, so the Hermes pod never holds them.

## Requirements

### Requirement: Off unless configured
The chart SHALL render none of this capability's objects or settings when no proxy CA is set.

#### Scenario: Block unset
- **WHEN** the chart is rendered without `agentVault.caCert`
- **THEN** it renders no `hermes-agent-vault` Secret source, no container has `HTTPS_PROXY`, `NO_PROXY`, `CURL_CA_BUNDLE` or `NODE_USE_ENV_PROXY`, the pod template has no `checksum/agent-vault` annotation, and the `hermes-config` ConfigMap has no `agent-vault-ca.crt` key

### Requirement: Hermes's HTTPS goes through the proxy
When a proxy CA is set, the `hermes` container SHALL send HTTPS requests through the proxy named by Secret `hermes-agent-vault`, except to destinations in the bypass list. The proxy URL SHALL reach the pod only from Infisical project `hermes`, environment `prod`.

#### Scenario: External API call
- **WHEN** Hermes calls an external HTTPS API not in the bypass list
- **THEN** the request goes through the proxy

#### Scenario: Cluster and tailnet destinations
- **WHEN** Hermes calls a destination in the bypass list, such as Dex or Aperture
- **THEN** the request goes direct

#### Scenario: No plaintext token in git
- **WHEN** the chart and its values are read
- **THEN** the session token appears in neither plaintext nor ciphertext

### Requirement: Hermes trusts the proxy CA
When a proxy CA is set, Hermes's Python, Node and curl clients SHALL trust it in addition to the system store and homekube's CA.

#### Scenario: Proxied TLS
- **WHEN** Hermes makes an HTTPS request through the proxy, which presents a certificate issued by its CA
- **THEN** the TLS handshake succeeds

#### Scenario: Existing trust kept
- **WHEN** Hermes calls a public HTTPS site or Dex
- **THEN** the TLS handshake still succeeds

### Requirement: Rotation restarts Hermes
The Hermes pod SHALL restart when the proxy URL changes in Infisical or the proxy CA changes.

#### Scenario: Session resealed
- **WHEN** a new proxy URL is saved in Infisical
- **THEN** within the sync interval the Secret is updated, the pod is replaced and the new session is in use

#### Scenario: CA changed
- **WHEN** a new proxy CA is deployed
- **THEN** the pod is replaced and trusts the new CA

### Requirement: Only the agent is proxied
The proxy settings SHALL be given only to the `hermes` container.

#### Scenario: State export
- **WHEN** the state-export sidecar runs
- **THEN** it has no proxy settings
