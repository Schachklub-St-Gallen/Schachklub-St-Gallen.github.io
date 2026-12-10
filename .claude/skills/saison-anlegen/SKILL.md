---
name: saison-anlegen
description: "Set up a new SMM or SGM Saison: Mannschaft pages, Teamcaptains, menu link, Zwischentabellen, PR. Use when a season has started or been drawn and has no pages yet, or when script/tabellen reports a missing season."
---

`script/saison` writes the pages; its header documents what it reads and writes. Terms: `GLOSSARY.md`.

## Steps

1. **Pages**: run `script/saison <smm|sgm> <jahr>` from the repo root. Done when it exits 0 and lists one page per Mannschaft.
   - **Season not listed with leagues yet**: stop and tell the user. swisschess publishes the groups once they are drawn.
   - **Any other FEHLER**: report the message to the user and stop.
   - **"Gruppe übersprungen" warnings**: those groups list no teams on swisschess yet, so a St. Gallen team in them has no page. Name them to the user and in the PR.
2. **Teamcaptains**: replace `TEAMCAPTAIN` on every new page with the name.
   - Source: the season's PDF from the Schweizerischer Schachbund (Spielplan with the teams' contacts). Ask the user for its link. Without one, search swisschess.ch for it. If neither works, leave `TEAMCAPTAIN` for the user to fill in, and say so in the PR.
   - In the PDF each team is listed by its number and name (e.g. "14101 St. Gallen 1"), followed by its venue and then its Teamcaptain. Check that the PDF's group for each team matches the page's group text.
   - Publish names only: never the phone numbers or email addresses that the PDF also lists.
3. **Zwischentabellen**: run `script/tabellen`. Done when it exits 0 and every new Mannschaft has a table under `_data/tabellen/<wettbewerb>/<jahr>/`.
4. **Review** `git diff` and the new pages. Every page should have its group, its Teamcaptain and its table, and the menu entry in `_config.yml` should point to the new season. Leave out Runde sections: the `runde-veroeffentlichen` skill adds them with the Rundenberichte.
5. **Verify**: `script/check` passes. It fails while a page still says `TEAMCAPTAIN`, but only after the build and link check, so in the "leave it for the user" case it is enough that this is its only failure: say so and go on.
6. **Publish**: on a new branch `saison/<wettbewerb>-<jahr>`, commit, push, and open a PR against `master` that names each Mannschaft with its group and Teamcaptain. Done when the PR URL is in your reply to the user. Merging is the user's call.
