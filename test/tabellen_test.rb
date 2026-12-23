# frozen_string_literal: true

# Tests for script/tabellen against recorded swisschess.ch group pages (test/fixtures/*.html,
# recorded with test/fixtures/aufnehmen). Run: ruby test/tabellen_test.rb (script/check runs it).

require "minitest/autorun"
require "tmpdir"
require "yaml"
require "date"
load File.expand_path("../script/tabellen", __dir__)

class TabellenTest < Minitest::Test
  def seite(name)
    nuxt_state(File.read(File.expand_path("fixtures/#{name}.html", __dir__)), name)
  end

  def team(wettbewerb, jahr, nummer)
    Team.new(wettbewerb: wettbewerb, jahr: jahr, nummer: nummer, liga: "L", gruppe: "G")
  end

  def test_laufende_gruppe_ist_zwischentabelle
    tabelle = auswerten(seite("sgm-laufend"), team("sgm", 2027, 1))
    assert_equal 8, tabelle[:ranking].size
    assert_equal [7, 2, false], tabelle.values_at(:runden, :gespielt, :schluss)
    assert_equal tabelle[:ranking].map { |t| t["rank"] }.sort, tabelle[:ranking].map { |t| t["rank"] }
  end

  def test_spielfrei_faellt_weg_und_namen_sind_getrimmt
    tabelle = auswerten(seite("smm-spielfrei"), team("smm", 2026, 3))
    namen = tabelle[:ranking].map { |t| t["name"] }
    assert_equal 7, namen.size
    refute namen.any? { |n| n.casecmp?("spielfrei") }
    assert_equal namen.map(&:strip), namen
    assert_equal [7, 7, true], tabelle.values_at(:runden, :gespielt, :schluss)
  end

  def test_doppelrunde_ist_nach_allen_paarungen_schlusstabelle
    tabelle = auswerten(seite("smm-doppelrunde"), team("smm", 2023, 3))
    assert_equal 4, tabelle[:ranking].size
    assert_equal [6, 6, true], tabelle.values_at(:runden, :gespielt, :schluss)
  end

  def test_sgm_runden_haben_einen_spieltag
    runden = auswerten(seite("sgm-laufend"), team("sgm", 2027, 1))[:termine]
    assert_equal (1..7).to_a, runden.map { |r| r[:runde] }
    assert_equal({ runde: 1, von: "2026-11-14", bis: "2026-11-14" }, runden[0])
    assert_equal({ runde: 7, von: "2027-03-06", bis: "2027-03-06" }, runden[6])
  end

  def test_smm_runden_haben_eine_spielwoche
    runden = auswerten(seite("smm-spielfrei"), team("smm", 2026, 3))[:termine]
    assert_equal 7, runden.size
    assert_equal({ runde: 1, von: "2026-03-09", bis: "2026-03-14" }, runden[0])
  end

  def test_runden_sind_nach_nummer_sortiert
    # swisschess lists this group's pairings starting with the 4. Runde.
    runden = auswerten(seite("smm-doppelrunde"), team("smm", 2023, 3))[:termine]
    assert_equal (1..6).to_a, runden.map { |r| r[:runde] }
    assert_equal({ runde: 1, von: "2023-04-10", bis: "2023-04-16" }, runden[0])
  end

  def paarung(runde, heim, gast, von, bis = von)
    { "round" => { "sort" => runde, "title" => "#{runde}. Runde" }, "play_date" => { "start" => von, "end" => bis },
      "team_home" => { "title" => heim }, "team_guest" => { "title" => gast } }
  end

  def test_nachholspiel_hat_sein_eigenes_datum
    runde = [paarung(1, "Triesen 1", "St. Gallen 1", "2023-11-18"), paarung(1, "Chur 1", "St. Gallen 2", "2023-11-04")]
    assert_equal [{ runde: 1, von: "2023-11-18", bis: "2023-11-18" }], termine(runde, "St. Gallen 1", "u")
    assert_equal [{ runde: 1, von: "2023-11-04", bis: "2023-11-04" }], termine(runde, "St. Gallen 2", "u")
  end

  def test_spielfreie_runde_hat_die_daten_der_gruppe
    runde = [paarung(2, "Chur 1", "Wil 1", "2026-11-21"), paarung(2, "Thal 1", "Buchs 1", "2026-12-05")]
    assert_equal [{ runde: 2, von: "2026-11-21", bis: "2026-12-05" }], termine(runde, "St. Gallen 3", "u")
  end

  def test_spielfreie_runde_der_aufzeichnung
    # St. Gallen 3 is spielfrei in the 6. Runde of the recorded group.
    runden = auswerten(seite("smm-spielfrei"), team("smm", 2026, 3))[:termine]
    assert_equal({ runde: 6, von: "2026-08-17", bis: "2026-08-22" }, runden[5])
  end

  def test_runde_ohne_datum_scheitert
    fehler = assert_raises(Fehler) { termine([paarung(1, "St. Gallen 1", "Wil 1", nil)], "St. Gallen 1", "u") }
    assert_match "1. Runde", fehler.message
  end

  def test_yaml_nennt_die_runden
    t = team("sgm", 2027, 1)
    tabelle = auswerten(seite("sgm-laufend"), t)
    daten = YAML.safe_load(yaml(t, tabelle), permitted_classes: [Date])
    assert_equal 2, daten["gespielt"]
    assert_equal 7, daten["runden"].size
    assert_equal({ "runde" => 2, "von" => Date.new(2026, 11, 21), "bis" => Date.new(2026, 11, 21) }, daten["runden"][1])
    assert_equal 8, daten["teams"].size
  end

  def test_falsche_gruppe_fehlt_st_gallen
    fehler = assert_raises(Fehler) { auswerten(seite("sgm-laufend"), team("sgm", 2027, 9)) }
    assert_match "St. Gallen 9 fehlt in der Rangliste", fehler.message
  end

  def test_seite_ohne_nuxt_data
    assert_raises(Fehler) { nuxt_state("<html></html>", "leer") }
  end

  def test_state_ohne_rangliste_oder_paarungen
    assert_raises(Fehler) { rangliste({}, "leer") }
    assert_raises(Fehler) { paarungen({}, "leer") }
  end

  def test_neue_saison_mit_ligen_fehlt
    state = seite("sgm-laufend")
    assert_equal [2027], fehlende_saisons("sgm", state, "u", 2026)
    assert_equal [], fehlende_saisons("sgm", state, "u", 2027)
  end

  def test_neue_saison_ohne_ligen_zaehlt_nicht
    # swisschess lists SMM 2027 before its leagues are drawn.
    assert_equal [], fehlende_saisons("smm", seite("smm-spielfrei"), "u", 2026)
  end

  def test_saisonliste_fehlt
    assert_raises(Fehler) { fehlende_saisons("sgm", {}, "u", 2026) }
  end

  def test_veroeffentlichte_runde_ist_der_hoechste_rundenbericht
    Dir.mktmpdir do |root|
      t = team("sgm", 2027, 1)
      assert_equal 0, veroeffentlichte_runde(t, root)
      dir = File.join(root, "_includes", "sgm", "2027", "sg1")
      FileUtils.mkdir_p(dir)
      %w[bericht-r2.md bericht-r10.md bericht-r3.md notiz.md].each { |f| File.write(File.join(dir, f), "") }
      assert_equal 10, veroeffentlichte_runde(t, root)
    end
  end

  def test_hinweis_wenn_die_seite_swisschess_voraus_ist
    t = team("sgm", 2027, 1)
    hinweis = rueckstand_hinweis(t, 2, 3)
    assert_match "SGM 2027 St. Gallen 1: HINWEIS: die Seite zeigt Runde 3, swisschess hat erst 2 Runden", hinweis
    assert_match "Zwischentabelle veraltet", hinweis
    assert_nil rueckstand_hinweis(t, 3, 3)
    assert_nil rueckstand_hinweis(t, 3, 2)
    assert_nil rueckstand_hinweis(t, 0, 0)
  end

  def test_exit_status_unterscheidet_fehlende_saisons
    assert_equal 0, exit_status(0, 0)
    assert_equal 2, exit_status(1, 0), "nur fehlende Saisons: die übrigen Tabellen sind aktuell"
    assert_equal 2, exit_status(3, 0)
    assert_equal 1, exit_status(0, 1)
    assert_equal 1, exit_status(2, 1), "ein anderer FEHLER überwiegt eine fehlende Saison"
  end

  # Runs main with --alle --bericht offline: teams and aktualisieren are replaced, a team in kaputt
  # fails like an unreachable group page, and the others return a group page whose season list is
  # saisons. Returns the exit status and the report.
  def main_offline(liste, saisons, kaputt: [])
    state = { "ssb_tournament-seasons-sgm" => saisons }
    define_singleton_method(:teams) { liste }
    define_singleton_method(:aktualisieren) do |team, bericht|
      raise Fehler, "#{team.url}: HTTP 500" if kaputt.include?(team)

      bericht[:aenderungen] << "#{team.label}: 3 Runden gespielt, Rang 5"
      bericht[:teams] << team
      state
    end
    Dir.mktmpdir do |dir|
      datei = File.join(dir, "bericht.json")
      status = nil
      capture_io { status = main(["--alle", "--bericht", datei]) }
      [status, JSON.parse(File.read(datei))]
    end
  end

  SAISON_2027 = { "season" => 2027, "leagues" => [{ "short" => "1" }] }.freeze
  SAISON_2028 = { "season" => 2028, "leagues" => [{ "short" => "1" }] }.freeze

  def test_main_ohne_fehler_schreibt_den_bericht
    status, bericht = main_offline([team("sgm", 2027, 1)], [SAISON_2027])
    assert_equal 0, status
    assert_equal "Zwischentabellen: SGM 2027 St. Gallen 1", bericht["titel"]
    assert_equal ["SGM 2027 St. Gallen 1: 3 Runden gespielt, Rang 5"], bericht["aenderungen"]
    assert_empty bericht["fehler"]
  end

  def test_main_zaehlt_eine_fehlende_saison_fuer_sich
    status, bericht = main_offline([team("sgm", 2027, 1)], [SAISON_2027, SAISON_2028])
    assert_equal NUR_SAISONS_FEHLEN, status
    assert_equal 1, bericht["fehler"].size
    assert_match(/\ASGM 2028: FEHLER: .*saison-anlegen/, bericht["fehler"].first)
    assert_equal "Zwischentabellen: SGM 2027 St. Gallen 1", bericht["titel"], "die übrigen Tabellen sind aktualisiert"
  end

  def test_main_ein_tabellenfehler_ueberwiegt_eine_fehlende_saison
    kaputt = team("sgm", 2027, 2)
    status, bericht = main_offline([team("sgm", 2027, 1), kaputt], [SAISON_2027, SAISON_2028], kaputt: [kaputt])
    assert_equal 1, status
    assert_equal ["SGM 2027 St. Gallen 2: FEHLER: #{kaputt.url}: HTTP 500"], bericht["fehler"].grep(/St. Gallen 2/)
    assert_equal 1, bericht["fehler"].grep(/SGM 2028/).size
  end

  def test_main_eine_unlesbare_saisonliste_ist_ein_anderer_fehler
    status, bericht = main_offline([team("sgm", 2027, 1)], nil)
    assert_equal 1, status
    assert_match(/\ASGM: FEHLER: Saisonliste nicht lesbar/, bericht["fehler"].first)
  end

  # Runs the real aktualisieren for St. Gallen 1 on the recorded SGM page (2 Runden played), with the
  # table file in dir holding alt (none when nil) and the team's page showing Runde seite_runde.
  # Returns the report and the table file's text.
  def aktualisieren_offline(alt:, seite_runde: 0)
    html = File.read(File.expand_path("fixtures/sgm-laufend.html", __dir__))
    define_singleton_method(:holen) { |_url| html }
    define_singleton_method(:veroeffentlichte_runde) { |_team| seite_runde }
    Dir.mktmpdir do |dir|
      datei = File.join(dir, "sgm", "sg1.yml")
      t = team("sgm", 2027, 1)
      t.define_singleton_method(:datei) { datei }
      if alt
        FileUtils.mkdir_p(File.dirname(datei))
        File.write(datei, alt)
      end
      bericht = { aenderungen: [], teams: [], hinweise: [], fehler: [] }
      capture_io { aktualisieren(t, bericht) }
      [bericht, File.read(datei)]
    end
  end

  def test_aktualisieren_meldet_eine_geaenderte_tabelle
    t = team("sgm", 2027, 1)
    neu = yaml(t, sgm_tabelle)
    bericht, datei = aktualisieren_offline(alt: yaml(t, sgm_tabelle(gespielt: 1)))
    assert_equal neu, datei
    assert_equal 1, bericht[:aenderungen].size
    assert_match(/\ASGM 2027 St. Gallen 1: 1 → 2 Runden gespielt, Rang \d+\z/, bericht[:aenderungen].first)
    assert_equal ["SGM 2027 St. Gallen 1"], bericht[:teams].map(&:label)
    assert_empty bericht[:hinweise]
  end

  def test_aktualisieren_meldet_eine_neue_tabelle
    bericht, datei = aktualisieren_offline(alt: nil)
    assert_equal yaml(team("sgm", 2027, 1), sgm_tabelle), datei
    assert_match "neu, 2 Runden gespielt", bericht[:aenderungen].first
  end

  def test_aktualisieren_meldet_eine_unveraenderte_tabelle_nicht
    bericht, = aktualisieren_offline(alt: yaml(team("sgm", 2027, 1), sgm_tabelle))
    assert_empty bericht[:aenderungen]
    assert_empty bericht[:teams]
  end

  def test_aktualisieren_meldet_den_hinweis
    bericht, = aktualisieren_offline(alt: yaml(team("sgm", 2027, 1), sgm_tabelle), seite_runde: 3)
    assert_equal 1, bericht[:hinweise].size
    assert_match "HINWEIS: die Seite zeigt Runde 3, swisschess hat erst 2 Runden", bericht[:hinweise].first
  end

  # The table of St. Gallen 1 after the 2. of 7 Runden of the recorded SGM group, and that table
  # changed: gespielt, St. Gallen 1's rank and the Schlusstabelle flag replaced.
  def sgm_tabelle(gespielt: 2, rang: nil, schluss: false)
    tabelle = auswerten(seite("sgm-laufend"), team("sgm", 2027, 1))
    ranking = tabelle[:ranking].map { |t| t["name"] == "St. Gallen 1" && rang ? t.merge("rank" => rang) : t }
    tabelle.merge(gespielt: gespielt, ranking: ranking, schluss: schluss)
  end

  def test_aenderung_nennt_runden_und_rang_vorher_und_nachher
    t = team("sgm", 2027, 1)
    alt = yaml(t, sgm_tabelle(gespielt: 2, rang: 4))
    assert_equal "SGM 2027 St. Gallen 1: 2 → 3 Runden gespielt, Rang 4 → 2", aenderung(t, alt, sgm_tabelle(gespielt: 3, rang: 2))
  end

  def test_aenderung_ohne_wechsel_nennt_den_stand
    t = team("sgm", 2027, 1)
    alt = yaml(t, sgm_tabelle(gespielt: 3, rang: 2))
    assert_equal "SGM 2027 St. Gallen 1: 3 Runden gespielt, Rang 2", aenderung(t, alt, sgm_tabelle(gespielt: 3, rang: 2))
  end

  def test_aenderung_der_schlusstabelle
    t = team("sgm", 2027, 1)
    alt = yaml(t, sgm_tabelle(gespielt: 6, rang: 3))
    assert_equal "SGM 2027 St. Gallen 1: 6 → 7 Runden gespielt, Rang 3 → 1, Schlusstabelle",
                 aenderung(t, alt, sgm_tabelle(gespielt: 7, rang: 1, schluss: true))
  end

  def test_aenderung_einer_alten_tabelle_ohne_gespielt
    # Tables written before script/tabellen recorded gespielt.
    t = team("sgm", 2027, 1)
    alt = yaml(t, sgm_tabelle(rang: 4)).sub(/^gespielt: .*\n/, "")
    assert_equal "SGM 2027 St. Gallen 1: 3 Runden gespielt, Rang 4 → 2", aenderung(t, alt, sgm_tabelle(gespielt: 3, rang: 2))
  end

  def test_aenderung_einer_neuen_tabelle
    t = team("sgm", 2027, 1)
    assert_equal "SGM 2027 St. Gallen 1: neu, 0 Runden gespielt, Rang 1", aenderung(t, nil, sgm_tabelle(gespielt: 0, rang: 1))
  end

  def test_commit_titel_fasst_die_mannschaften_einer_saison_zusammen
    teams = [team("smm", 2026, 3), team("sgm", 2027, 2), team("sgm", 2027, 1), team("sgm", 2026, 4)]
    assert_equal "Zwischentabellen: SGM 2026 St. Gallen 4; SGM 2027 St. Gallen 1, 2; SMM 2026 St. Gallen 3",
                 commit_titel(teams)
  end

  def test_halbe_punkte_bleiben_zahlen
    assert_equal "34", zahl(34.0)
    assert_equal "26.5", zahl(26.5)
  end

  def test_jede_mannschaftsseite_nennt_ihre_gruppe
    liste = teams
    refute_empty liste
    liste.each { |t| refute_empty t.liga, t.label; refute_empty t.gruppe, t.label }
  end
end
