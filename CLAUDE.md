# herminator

Packaging and deploying [Hermes Agent](https://hermes-agent.nousresearch.com/) (Nous Research) onto the homekube Raspberry Pi k8s cluster. The Helm chart is in `chart/`.

## Records

- **Decisions**: ADRs in `docs/adr/`, written through `domain-modeling` and only for decisions that are hard to reverse, surprising without context, and the result of a real trade-off.
- **Archive**: `docs/archive/` (decision log, changelog, Spec 001, OpenSpec specs and changes) is read-only history; never append to it. Search it when an old decision number or OpenSpec capability is cited. What changed is recorded by merged PRs.
- **Cross-repo boundary**: `homekube-apps` owns the ArgoCD `Application`, its image pins and the Dex `staticClients` entry ([ADR-0002](docs/adr/0002-chart-here-wiring-in-homekube-apps.md)). A change that needs both sides gets a PR in each repo, cross-linked.

## Agent skills

Use a Matt Pocock skill whenever one covers the task (spec, tickets, grilling, glossary/ADRs, triage, PR body, review); never hand-write the equivalent. Many run only as slash commands (`/to-spec`, `/to-tickets`, `/grill-with-docs`, `/triage`): ask the user to run the command.

### Issue tracker

GitHub Issues on `jangroth/herminator`, not homekube's shared tracker. See `docs/agents/issue-tracker.md`.

### Triage labels

The five default labels. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` at the root, ADRs in `docs/adr/`. See `docs/agents/domain.md`.
