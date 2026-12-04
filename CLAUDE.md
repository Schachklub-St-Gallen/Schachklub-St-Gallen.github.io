# CLAUDE.md

Verify site changes with `scripts/check-site.sh`: it builds and link-checks the site like CI's `build` job, on any local Ruby version.

## Agent skills

### Issue tracker

Issues are tracked in this repo's GitHub Issues (Schachklub-St-Gallen/Schachklub-St-Gallen.github.io) via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root (both created when first needed). See `docs/agents/domain.md`.
