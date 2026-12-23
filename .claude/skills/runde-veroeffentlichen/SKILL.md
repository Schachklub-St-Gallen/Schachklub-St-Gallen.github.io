---
name: runde-veroeffentlichen
description: "Publish the results of played SMM or SGM Runden: Rundenberichte, Mannschaft pages, Rundenbeitrag, PR. Use when the user sends a Runde's results or a Teamcaptain's report on one."
---

Terms: `GLOSSARY.md`. Templates for the Rundenbeitrag: `_posts/2025-11-01-sgm-runde-1.md` (one Runde) and `_posts/2026-10-11-smm-runde-7-8-9.md` (several Runden, a Teamcaptain's text, Schlusstabellen).

## Steps

1. **Read the results** the user sent (files, pasted text or a mail). Done when, for every Mannschaft of the Saison and every Runde sent, you hold its match with every Brett, or know it was spielfrei.
   - **Saison**: the year the Saison ends in, whatever the source calls it ("SGM 2026-27" is SGM 2027). Its Mannschaft pages are `<smm|sgm>/<jahr>/sgN/index.md`. If they are missing, stop: the Saison must be set up first with the `saison-anlegen` skill.
   - **Check** every match: its Bretter add up to its result. A mismatch is a question for the user.
2. **Look up each Runde's date** under `runden` in the Mannschaft's table, `_data/tabellen/<smm|sgm>/<jahr>/sgN.yml` (format: `script/tabellen`'s header). If the Runde is missing there, run `script/tabellen` first; if it is still missing, use the Spielplan on the group's swisschess page (the link in the Mannschaft page's `swisschess-resultate` include). The date is `von` when `von` = `bis`, otherwise the Saturday between them. A match played on another day than swisschess shows has the date the results name; add it to `AUSNAHMEN` in `script/lib/rundenberichte.rb`, which checks every date. Done when every Runde has its date; ask the user for one you cannot find.
3. **Write the Rundenberichte**: one file per Mannschaft and Runde, `_includes/<smm|sgm>/<jahr>/sgN/bericht-r<runde>.md`, in the format below.
4. **Add the Runde to each Mannschaft page**: a section `## <runde>. Runde - <TT. Monat JJJJ>` (as `## 3. Runde - 13. Dezember 2025`) with `{% include <smm|sgm>/<jahr>/sgN/bericht-r<runde>.md %}`. The sections sit below the table, newest first. Done when every Rundenbericht from step 3 is on its page.
   - **First Rundenbericht of the Saison**: it is now the aktuelle Saison. Point the SMM or SGM menu entry in `_config.yml` at it, and in `info/index.md` its list of Teamcaptains: one link per Mannschaft, with every Teamcaptain the Mannschaft page names (`A und B` for two). `script/check` checks the links, not the names.
5. **Write the Rundenbeitrag** `_posts/<heute>-<smm|sgm>-runde-<runde>[-<runde>…].md`, as in the templates:
   - **Title**: `<runde>. Runde <SMM|SGM>`; for several Runden `1. und 2. Runde SGM`, `7., 8. und 9. Runde SMM`. **Subtitle**: the headline of the Runden, a win or a draw if there is one.
   - **Text**: a short, factual summary of every Mannschaft's result per Runde, written as `2.5:3.5` from St. Gallen's side. Name a home or away match only when the source says which it is: the order of a pairing does not tell. While Runden remain, end with `Alle Zwischentabellen der laufenden <SMM|SGM>-Saison findet ihr [hier](/<smm|sgm>/<jahr>/sg1).`
   - **Rundenberichte**: the includes, St. Gallen 1 first; for several Runden under `## <runde>. Runde` each. Link the Zwischentabellen, since an embedded one shows later Runden too; after the last Runde, embed the Schlusstabellen instead.
   - Propose the title, subtitle and text to the user before going on. Done when the user agrees.
6. **Check the Zwischentabellen**: run `script/tabellen` and review its diff as in step 2 of the `tabellen-aktualisieren` skill. A change goes into this branch. A `HINWEIS` means swisschess does not have the Runde yet: the tables stay behind, and the PR says they must be updated once it does. Either way, go on to step 7.
7. **Verify**: done when `script/check` passes and `script/screenshot` of each page the change adds or edits prints no warning and shows the page as intended.
8. **Publish**: on a new branch `bericht/<smm|sgm>-<jahr>-runde-<runde>[-<runde>…]` from `master`, commit, and open a PR with `script/pr`. Done when the PR URL is in your reply to the user. Merging is the user's call.

## Rundenbericht format

```
### <Heim> - <Gast> (<a> - <b>)

| Brett | <Heim> | <Gast> | <a>-<b> |
| --- | --- | --- | --- |
| 1 | Vorname Name (Elo) | Vorname Name (Elo) | 1-0 |
```

- **Result**: in the heading as decimals (`2.5 - 3.5`), in the table's head cell with ½ (`2½-3½`).
- **Bretter**: `1-0`, `0-1`, `½-½` or `0-0`, from the Heim side. A Forfait names the absent player as `FF`.
- **Spielfrei**: the file is the one line `### St. Gallen N (spielfrei)`.
- **Teamcaptain's text**: below the table, in the author's wording, corrected as in the conventions of the `bericht-veroeffentlichen` skill, signed `_Vorname Nachname_`.
