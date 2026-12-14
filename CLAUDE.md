# herminator

Packaging and deploying [Hermes Agent](https://hermes-agent.nousresearch.com/) (Nous Research) onto the homekube Raspberry Pi k8s cluster. The Helm chart is in `chart/`.

## Records

- **Archive**: `docs/archive/` (decision log, changelog, Spec 001, OpenSpec specs and changes) is read-only history. Search it when an old decision number or OpenSpec capability is cited. Merged PRs record what changed.
- **Cross-repo boundary**: `homekube-apps` owns the deployment wiring ([ADR-0002 (chart here, wiring in homekube-apps)](docs/adr/0002-chart-here-wiring-in-homekube-apps.md)). A change that needs both sides gets a PR in each repo, cross-linked.

## Agent skills

Use a Matt Pocock skill whenever one covers the task (spec, tickets, grilling, glossary/ADRs, triage, PR body, review), in place of hand-writing the equivalent. Many run only as slash commands (`/to-spec`, `/to-tickets`, `/grill-with-docs`, `/triage`): ask the user to run the command.

### Issue tracker

Read and write issues on `jangroth/herminator`, the tracker for this repo alone, with the `gh` commands in `docs/agents/issue-tracker.md`.

### Triage labels

The default label names; see `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` at the root, ADRs in `docs/adr/` written through `domain-modeling`. See `docs/agents/domain.md`.
