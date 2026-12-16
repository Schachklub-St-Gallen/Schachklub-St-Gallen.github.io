---
name: bericht-veroeffentlichen
description: "Publish a Gastbericht sent by mail (a member's report on a tournament, with Word document and photos) as a post and open a PR. Use when the user points at a mail with a Bericht to put on the site, or when a published Bericht needs a correction or addition."
---

A Gastbericht is the author's text: it goes on the site nearly word for word, signed with their name. `_posts/2026-12-07-maedchen-rapidmeisterschaft.md` and `_posts/2026-12-01-tg-jugendschachturnier.md` are the templates for text and structure; for photos and their Bildlegenden, only the first.

## Steps

1. **Read the mail** (Gmail: `from:<absender> after:<tag> before:<tag+1>`) and download every attachment. Done when you hold the report text, every photo, and every other request in the mail.
   - **Word document**: `.claude/skills/bericht-veroeffentlichen/docx-zu-markdown <datei>` prints it as Markdown, links included.
   - **Requests besides the Bericht** (a question, a deadline): carry them to the user in step 5; they stay out of the post.
2. **Check the facts** on chess-results.com (the report's links, or a search for the tournament): date, place, ranks and points of every club player named. Done when each number in the post matches the Rangliste, or the mismatch is a question for the user.
3. **Ask the user** only what the conventions below leave open: title and subtitle (propose them from the mail's subject and the report's first line), a mismatch from step 2, a photo whose subject you cannot tell apart. Done when every open question has an answer.
4. **Write the post** `_posts/<maildatum>-<slug>.md` (`layout: post`, `title`, `subtitle`, `thumbnail-img`) and prepare each photo with `script/foto --klein <anhang> assets/img/<maildatum>-<slug>[-<motiv>].jpg`. Then look at the post as rendered with `script/screenshot <post> <datei>.png`, again after every change to a photo. Done when `script/check` passes, `script/screenshot` of each page the change adds or edits prints no warning, and the latest image shows each Bildlegende alone on the line directly below its photo.
5. **Publish**: on a new branch from `master`, commit the post and photos, and open a PR with `script/pr`. Done when the PR URL and the requests from step 1 are in your reply to the user. Merging is the user's call.

## Conventions

- **Text**: the author's wording, corrected only for:
  - the club's name: "Schachklub St. Gallen" (for "SK", "SKSG", "Schachclub");
  - "Podest" for "Podium";
  - relative dates ("dieses Wochenende", "gestern"), which become the date from step 2, so the post stays true when read later;
  - spelling and grammar slips.
- **Facts**: what the author wrote. A result the author left out (a player's rank, a loss) stays out.
- **Links**: every link in the Word document stays, on the same text.
- **Ranglisten**: last paragraph before the signature, `Ranglisten auf chess-results.com: [U10](…), [U12](…)`.
- **Signature**: last line, the author's name in italics: `_Vorname Nachname_`.
- **Nachtrag** (a correction or addition to a published Bericht, sent by someone other than its author): skip step 1. A fact (a rank, a fellow player, where a player trains) goes straight into the post, checked as in step 2, and the signature stays. A judgement or a new paragraph in the author's voice goes in only after the author or the user agrees: put it to the user.
- **Photos**: kleine Fotos (sizes in the header of `script/foto`). The author sending them stands for the consent of everyone pictured. The first photo is the `thumbnail-img`. Each photo sits after the paragraph about who is on it, with a Bildlegende in italics naming them; on a podium photo it lists names left to right with their rank.
