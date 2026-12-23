# Coding standards

Read during review. Each rule is a judgement call; `script/check` enforces what can be checked mechanically.

1. **Scripts document themselves in their header**: usage, what they read and write, how they fail, exit code (as `script/check` and `script/tabellen` do). Skills and docs point at that header instead of restating it, so a change to the script is a one-place edit.
2. **Includes document their params in a Liquid comment**, and render a link to a missing anchor when params or data are missing, so htmlproofer fails the build (as `_includes/swisschess-resultate.html` and `_includes/tabelle.html` do).
3. **Page text, docs and `GLOSSARY.md` itself use the glossary's terms**, never the ones it lists under _Avoid_.
4. **Generated files are only changed by their generator**: `_data/tabellen/` by `script/tabellen`, `test/fixtures/*.html` by `test/fixtures/aufnehmen`. After a change to a generator, the PR says which regenerated changes come from it and which are new data from the source.
5. **Scripts with logic of their own have a test in `test/`** (`*_test.rb` or `*_test.py`, which `script/check` runs), offline, on inputs recorded in `test/fixtures/` or built in the test (as `test/tabellen_test.rb` and `test/bilder_test.rb` do). Each test goes red when the behaviour it names breaks.
6. **Scripts run on Linux and macOS**: bash 3.2, no GNU-only options (`${x,,}`, `mktemp --suffix`, `sed -i` without a suffix argument). `script/lint` finds these in the bash scripts; this rule covers what it cannot see, such as Ruby or Python calling such tools.
7. **The club's own styles go in `assets/css/custom-styles.css`**, kept apart from the theme's `assets/css/beautifuljekyll.css`, so they are found in one place and survive a theme update.
8. **Workflows call scripts**: a `run:` block in `.github/workflows/` calls scripts and passes their output on (to `gh`, to files, to `$GITHUB_OUTPUT`). Logic of its own (building a text, choosing between cases, editing text with `sed`) goes into `script/` with a test under rule 5, as `script/tabellen-texte` and `script/tabellen-github` do for the Zwischentabellen workflow, so it is tested before the workflow first runs on `master`.
