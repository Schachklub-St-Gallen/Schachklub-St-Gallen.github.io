---
name: tabellen-aktualisieren
description: "Update the SMM and SGM Zwischentabellen from swisschess.ch and open a PR. Use after an SMM or SGM Runde was played, or when a team page's table is out of date."
---

`script/tabellen` does the work; its header documents what it reads and writes. A table that is already a Schlusstabelle stays untouched.

## Steps

1. **Run** `script/tabellen` from the repo root. Done when it exits 0.
   - **FEHLER line**: a group code or swisschess' page format is wrong; the message names which. Fix a wrong `liga`/`gruppe` code on the team page (the code is in the group's URL on swisschess.ch) and rerun. If swisschess changed its page format, stop and report the message to the user.
   - **Saison warning** ("swisschess führt diese Saison, aber … fehlt"): the season has no pages yet, so its tables cannot be updated. Tell the user; setting up a season is issue #24, outside this skill.
2. **Review** `git diff _data/tabellen`. Done when every changed file's change is a played Runde: new points, new ranks, or `schluss: true` after the last Runde. Report anything else (a team renamed or vanished, points going down) to the user before going on.
   - No diff: tell the user the tables are current and stop.
3. **Verify**: `script/check` passes.
4. **Publish**: on a new branch `tabellen/<datum>`, commit `_data/tabellen` with a message naming the updated teams, push, and open a PR against `master`. Done when the PR URL is in your reply to the user. Merging is the user's call.
