---
name: turnier-abschliessen
description: "Publish a finished club tournament (Stadtmeisterschaft, Klubmeisterschaft, Rapidturnier, …): Schlussrangliste table, tournament page update, Schlussbericht post, photos, PR. Use when a tournament was played and its results or report go on the site."
---

A title tournament (Stadtmeisterschaft, Klubmeisterschaft, …) has a page at `turniere/<turnier>/<jahr>/index.md`; the previous year's page and Schlussbericht are the templates. A **Rapidturnier** has no page and no title: it gets a post with its Rangliste, and `_posts/2026-03-23-rapid.md` is the template. Each step is done when its file exists and matches the template's structure.

## Steps

1. **Schlussrangliste**: save the Swiss-Manager export to a file and run `script/rangliste <export> <ziel.html>`. It writes the club's table markup and checks that results add up and every game is in both players' rows: a problem it reports is a misread export, so fix the input, never the check.
   - **Ziel**: title tournament: `_includes/turniere/<turnier>/<jahr>/resultate.html`; with round results too, split into tab nav in `resultate.html` plus `schlussrangliste.html`, `runde-N.html`, as the previous year does. Rapidturnier: `_includes/turniere/rapidturnier/<jahr>/<monat>/schlussrangliste.html`.
   - **Opponents**: the export's round columns give the opponent's rank (Rg.), not the Startnummer. Read games through the rank when writing about them.
   - **Names**: keep "Nachname Vorname" from the Swiss-Manager export, but spell each player as the repo already does (`grep` the surname): the export can carry typos.
   - **Verein**: the export leaves it empty for some club members. A player in a St. Gallen SMM lineup (`_includes/smm/<jahr>/sg*/`) is a member of "St. Gallen Sk". Check there before searching the web.
   - **Rangliste changes** (withdrawals, removed players, renumbering) are the user's call: ask.
2. **Tournament page** (title tournament only): replace the Startliste with `### Resultate` plus the include, and add the report link above it, as `turniere/stadtmeisterschaft/2024/index.md` does:
   `Den Schlussbericht zur letzten Runde findet ihr bei den Berichten: **[<Titel>](/<post-slug>)**`
3. **Post**: `layout: post`. Every fact comes from the Rangliste or `terminkalender/<jahr>/index.md`, and every player is spelled as in the Rangliste; special prizes, thanks and signature come from the user.
   - Title tournament: the Schlussbericht, `_posts/<datum>-<turnier>-<jahr>-schlussbericht.md`, title "<Sieger> ist <Turnier>meister <jahr>!".
   - Rapidturnier: `_posts/<datum>-rapid.md`, title "Rapidturnier vom <Spieldatum>" (or its seasonal name, such as "Weihnachts-Rapidturnier <jahr>"), the podium with points, then the table include.
4. **Photos**: `script/foto <foto> assets/img/<turnier>/<jahr>/siegerfoto.jpg`, a grosses Foto (sizes in the header of `script/foto`). Embed it (and set `thumbnail-img`) only once the user confirms everyone pictured agreed to publication; until then keep the file unreferenced.
5. **Verify**: `script/check` passes, and `script/screenshot` of the post (and of the tournament page, for a title tournament) prints no warning and shows the Schlussrangliste whole.
6. **Publish**: on a new branch from `master`, commit, and open a PR with `script/pr`. Done when the PR URL is in your reply to the user. Merging is the user's call.
