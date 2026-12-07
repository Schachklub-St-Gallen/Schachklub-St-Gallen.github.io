---
name: turnier-abschliessen
description: "Publish a finished club tournament (Stadtmeisterschaft, Klubmeisterschaft, …): Schlussrangliste table, tournament page update, Schlussbericht post, photos. Use when a tournament was played and its results or report go on the site."
---

A tournament has a page at `turniere/<turnier>/<jahr>/index.md`; the previous year's page and Schlussbericht are the templates. Each step is done when its file exists and matches the template's structure.

## Steps

1. **Schlussrangliste**: `_includes/turniere/<turnier>/<jahr>/resultate.html`, in the previous year's table markup (`results-table`, `s1`, `g1b`/`g1`/`g2` row classes, `&frac12;`). With round results too, split into tab nav in `resultate.html` plus `schlussrangliste.html`, `runde-N.html`, as the previous year does.
   - **Names**: keep "Nachname Vorname" from the Swiss-Manager export, but spell each player as the repo already does (`grep` the surname): the export can carry typos.
   - **Verein**: the export leaves it empty for some club members. A player in a St. Gallen SMM lineup (`_includes/smm/<jahr>/sg*/`) is a member of "St. Gallen Sk". Check there before searching the web.
   - **Rangliste changes** (withdrawals, removed players, renumbering) are the user's call: ask.
2. **Tournament page**: replace the Startliste with `### Resultate` plus the include, and add the report link above it, as `turniere/stadtmeisterschaft/2024/index.md` does:
   `Den Schlussbericht zur letzten Runde findet ihr bei den Berichten: **[<Titel>](/<post-slug>)**`
3. **Schlussbericht**: `_posts/<datum>-<turnier>-<jahr>-schlussbericht.md`, `layout: post`, title "<Sieger> ist <Turnier>meister <jahr>!". Every fact comes from the Rangliste or `terminkalender/<jahr>/index.md`, and every player is spelled as in the Rangliste; special prizes, thanks and signature come from the user.
4. **Photos**: `script/foto <foto> assets/img/<turnier>/<jahr>/siegerfoto.jpg`, a grosses Foto (sizes in the header of `script/foto`). Embed it (and set `thumbnail-img`) only once the user confirms everyone pictured agreed to publication; until then keep the file unreferenced.
5. **Verify**: `script/check` passes.
