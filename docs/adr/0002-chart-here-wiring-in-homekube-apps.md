# This repo owns the Helm chart; homekube-apps owns the wiring

Hermes's manifests are a Helm chart in `chart/`, versioned and reviewed here. `homekube-apps` owns the thin ArgoCD `Application` that deploys it (tracking this repo's `HEAD`), its value overrides including the image pins ([ADR-0007 (image pins in homekube-apps)](0007-image-pins-in-homekube-apps.md)), and the Dex `staticClients` entry. A change that needs both sides lands as a PR in each repo.

Replaces [Decision 003](../archive/decisions/DECISIONS.md).
