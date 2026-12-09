# CLAUDE.md

Verify site changes with `script/check`: it builds and link-checks the site like CI's `build` job, on Ruby 3.3 or newer (`.ruby-version`).
Preview them at http://localhost:4000 with `script/serve`, or see one page as a PNG with `script/screenshot`.

## Agent skills

### Issue tracker

Issues are tracked in this repo's GitHub Issues (Schachklub-St-Gallen/Schachklub-St-Gallen.github.io) via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root (both created when first needed). See `docs/agents/domain.md`.
