# frozen_string_literal: true

# Tests for script/tabellen-texte, the issue and PR texts of the Zwischentabellen workflow.
# Run: ruby test/tabellen_texte_test.rb (script/check runs it).

require "minitest/autorun"
load File.expand_path("../script/tabellen-texte", __dir__)

class TabellenTexteTest < Minitest::Test
  LAUF = "https://github.com/o/r/actions/runs/1"
  KOPF = "> *Automatisch erstellt vom [Zwischentabellen](#{LAUF})-Workflow-Lauf.*"
  SAISON = "SMM 2027: FEHLER: swisschess führt diese Saison, aber smm/2027/ fehlt (Saison zuerst anlegen: Skill saison-anlegen, script/saison smm 2027)"

  def bericht(aenderungen: ["SGM 2027 St. Gallen 1: 2 → 3 Runden gespielt, Rang 4 → 2"], hinweise: [], fehler: [])
    { "titel" => "Zwischentabellen: SGM 2027 St. Gallen 1", "aenderungen" => aenderungen, "hinweise" => hinweise, "fehler" => fehler }
  end

  def test_pr_text_listet_die_aenderungen
    assert_equal "#{KOPF}\n\n- SGM 2027 St. Gallen 1: 2 → 3 Runden gespielt, Rang 4 → 2\n",
                 pr_text(lauf: LAUF, bericht: bericht)
  end

  def test_pr_text_mit_hinweisen_und_teilweisem_fehlschlag
    hinweis = "SGM 2027 St. Gallen 1: HINWEIS: die Seite zeigt Runde 4, swisschess hat erst 3 Runden"
    text = pr_text(lauf: LAUF, bericht: bericht(hinweise: [hinweis]), issue: 7)
    assert_equal "#{KOPF}\n\n**Achtung: Lauf teilweise fehlgeschlagen, siehe #7.**\n\n" \
                 "- SGM 2027 St. Gallen 1: 2 → 3 Runden gespielt, Rang 4 → 2\n\n- #{hinweis}\n", text
  end

  def test_issue_bei_fehlender_saison_verweist_auf_saison_anlegen
    text = issue_text(lauf: LAUF, status: 2, bericht: bericht(fehler: [SAISON]), log: "", branch: "tabellen/automatisch")
    assert text.start_with?("#{KOPF}\n\n")
    assert_match "mit dem Skill `saison-anlegen` anlegen", text
    assert_match "PR vom Branch `tabellen/automatisch`", text
    assert_match "```\n#{SAISON}\n```", text
  end

  def test_issue_bei_anderem_fehler_nennt_die_fehler
    fehler = "SGM 2027 St. Gallen 1: FEHLER: https://swisschess.ch/x: HTTP 500"
    text = issue_text(lauf: LAUF, status: 1, bericht: bericht(fehler: [fehler]), log: "", branch: "b")
    assert_match "Keine Zwischentabellen aktualisiert", text
    refute_match "saison-anlegen", text
    assert_match "```\n#{fehler}\n```", text
  end

  def test_issue_ohne_bericht_zeigt_das_ende_des_logs
    log = "#{"x" * 30_000}\nscript/tabellen: smm/2026/sg1/index.md: kein swisschess-resultate.html-Include gefunden\n"
    text = issue_text(lauf: LAUF, status: 1, bericht: nil, log: log, branch: "b")
    assert_match "kein swisschess-resultate.html-Include gefunden\n```", text
    assert_operator text.size, :<, 21_000
  end

  def test_issue_bei_rotem_check_nach_erfolgreichem_lauf
    text = issue_text(lauf: LAUF, status: 0, bericht: bericht, log: "", branch: "b", check_log: "- _site/x.html\n  * 404\n")
    assert_match "schlägt `script/check` oder `script/ueberlauf` fehl", text
    assert_match "```\n- _site/x.html\n  * 404\n```", text
    refute_match "Keine Zwischentabellen aktualisiert", text
    refute_match "saison-anlegen", text
  end

  def test_issue_bei_fehlender_saison_und_rotem_check
    text = issue_text(lauf: LAUF, status: 2, bericht: bericht(fehler: [SAISON]), log: "", branch: "b", check_log: "404\n")
    assert_match "saison-anlegen", text
    assert_match "schlägt `script/check` oder `script/ueberlauf` fehl", text
  end

  def test_issue_bei_gescheitertem_push
    text = issue_text(lauf: LAUF, status: 0, bericht: bericht, log: "", branch: "tabellen/automatisch", push_log: "gh pr create failed\n")
    assert_match "der Push auf `tabellen/automatisch` oder das Öffnen oder Aktualisieren des PRs ist fehlgeschlagen", text
    assert_match "```\ngh pr create failed\n```", text
    refute_match "Keine Zwischentabellen aktualisiert", text
  end

  def test_issue_bei_fehlender_saison_und_gescheitertem_push
    text = issue_text(lauf: LAUF, status: 2, bericht: bericht(fehler: [SAISON]), log: "", branch: "b", push_log: "rejected\n")
    assert_match SAISON, text
    assert_match "```\nrejected\n```", text
  end

  def test_veraltet_setzt_die_warnung_unter_den_kopf
    alt = "#{KOPF}\n\n- SGM 2027 St. Gallen 1: 3 Runden gespielt, Rang 5\n"
    neu = veraltet(alt, lauf: "https://l/2", issue: 7)
    assert_equal "#{KOPF}\n\n**Achtung: der [letzte Lauf](https://l/2) ist fehlgeschlagen, siehe #7. " \
                 "Diese Zwischentabellen stammen von einem früheren Lauf.**\n\n- SGM 2027 St. Gallen 1: 3 Runden gespielt, Rang 5\n", neu
  end

  def test_veraltet_ersetzt_eine_fruehere_warnung
    alt = pr_text(lauf: LAUF, bericht: bericht, issue: 7)
    einmal = veraltet(alt, lauf: "https://l/2", issue: 7)
    zweimal = veraltet(einmal, lauf: "https://l/3", issue: 7)
    assert_equal 1, zweimal.scan("letzte Lauf").size
    assert_match "(https://l/3)", zweimal
    assert_match "Lauf teilweise fehlgeschlagen, siehe #7", zweimal
    assert_equal veraltet(alt, lauf: "https://l/3", issue: 7), zweimal
  end

  def test_schliess_kommentare
    assert_equal "> *Automatisch geschlossen: der [Zwischentabellen](#{LAUF})-Workflow-Lauf findet keine Änderung " \
                 "gegenüber `master` mehr.*\n", pr_geschlossen(lauf: LAUF, base: "master")
    assert_equal "> *Automatisch geschlossen: der [Zwischentabellen](#{LAUF})-Workflow-Lauf aktualisiert alle " \
                 "Zwischentabellen wieder.*\n", issue_geschlossen(lauf: LAUF)
  end
end
