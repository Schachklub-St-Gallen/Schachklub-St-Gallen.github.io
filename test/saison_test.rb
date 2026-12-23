# frozen_string_literal: true

# Tests for script/saison: the season list from a recorded swisschess.ch group page
# (test/fixtures/sgm-laufend.html), group pages as small hand-made states.
# Run: ruby test/saison_test.rb (script/check runs it).

require "minitest/autorun"
load File.expand_path("../script/saison", __dir__)

class SaisonTest < Minitest::Test
  def fixture(name)
    nuxt_state(File.read(File.expand_path("fixtures/#{name}.html", __dir__)), name)
  end

  def gruppe(*namen)
    ranking = namen.each_with_index.map { |n, i| { "rank" => i + 1, "name" => n, "rounds" => 0, "team_points" => 0, "player_points" => 0 } }
    { "ssb_group-1-detail" => [{ "ranking_json" => ranking }] }
  end

  def test_ligen_der_saison
    ligen = ligen("sgm", 2027, fixture("sgm-laufend"), "u")
    assert_equal %w[1BL 2BL 1RL 2RL 3RL], ligen.map { |l| l["short"] }
  end

  def test_saison_ohne_ligen
    fehler = assert_raises(Fehler) { ligen("smm", 2027, fixture("smm-spielfrei"), "u") }
    assert_match "noch nicht mit Ligen", fehler.message
  end

  def test_ligen_im_falschen_format
    state = { "ssb_tournament-seasons-sgm" => [{ "season" => 2027, "leagues" => [{ "short" => "1BL", "title" => "1. Bundesliga" }] }] }
    assert_raises(Fehler) { ligen("sgm", 2027, state, "u") }
  end

  def test_gruppentext
    zone = { "short" => "2BL", "title" => "2. Bundesliga", "groups" => [{ "short" => "A", "title" => "Zone A" }, { "short" => "B", "title" => "Zone B" }] }
    nlb = { "short" => "NLB", "title" => "Nationalliga B", "groups" => [{ "short" => "O", "title" => "Ost" }, { "short" => "W", "title" => "West" }] }
    liga2 = { "short" => "2", "title" => "2. Liga", "groups" => [{ "short" => "O1", "title" => "Ost 1" }, { "short" => "O2", "title" => "Ost 2" }] }
    bl1 = { "short" => "1BL", "title" => "1. Bundesliga", "groups" => [{ "short" => "1BL", "title" => "1. Bundesliga" }] }
    assert_equal "2. Bundesliga, Zone B", gruppentext("sgm", zone, zone["groups"][1])
    assert_equal "NLB, Gruppe Ost", gruppentext("smm", nlb, nlb["groups"][0])
    assert_equal "2. Liga, Gruppe Ost 1", gruppentext("smm", liga2, liga2["groups"][0])
    assert_equal "1. Bundesliga", gruppentext("sgm", bl1, bl1["groups"][0])
  end

  def test_mannschaften_aus_allen_gruppen
    ligen = ligen("sgm", 2027, fixture("sgm-laufend"), "u")
    seiten = {
      "https://swisschess.ch/de/t/sgm/2027/2BL/B" => fixture("sgm-laufend"),
      "https://swisschess.ch/de/t/sgm/2027/3RL/S" => gruppe("Wil 1", "St. Gallen 4"),
      "https://swisschess.ch/de/t/sgm/2027/1RL/D" => gruppe("St. Gallen 2", "St. Gallen Wölfe 1")
    }
    liste = mannschaften("sgm", 2027, ligen) { |url| seiten.fetch(url) { gruppe("Chur 1", "St. Gallener 3") } }
    assert_equal [1, 2, 4], liste.map(&:nummer)
    assert_equal ["2BL", "B", "2. Bundesliga, Zone B"], liste[0].to_a.drop(1)
    assert_equal ["3RL", "S", "3. Regionalliga, Zone S"], liste[2].to_a.drop(1)
  end

  def test_gruppencode_mit_leerzeichen
    ligen = [{ "short" => "3", "title" => "3. Liga", "groups" => [{ "short" => "NW1", "title" => "Nordwest 1" }, { "short" => "NW 3", "title" => "Nordwest 3" }] }]
    seiten = { "https://swisschess.ch/de/t/smm/2027/3/NW1" => gruppe("Olten 3"), "https://swisschess.ch/de/t/smm/2027/3/NW%203" => gruppe("St. Gallen 3") }
    liste = mannschaften("smm", 2027, ligen) { |url| seiten.fetch(url) }
    assert_equal [["3", "NW%203", "3. Liga, Gruppe Nordwest 3"]], liste.map { |m| m.to_a.drop(1) }
  end

  def test_mannschaft_in_zwei_gruppen
    ligen = [{ "short" => "3RL", "title" => "3. Regionalliga", "groups" => [{ "short" => "S", "title" => "Zone S" }, { "short" => "T", "title" => "Zone T" }] }]
    fehler = assert_raises(Fehler) { mannschaften("sgm", 2027, ligen) { gruppe("St. Gallen 3") } }
    assert_match "zwei Gruppen", fehler.message
  end

  def test_keine_mannschaft
    ligen = [{ "short" => "1BL", "title" => "1. Bundesliga", "groups" => [{ "short" => "1BL", "title" => "1. Bundesliga" }] }]
    assert_raises(Fehler) { mannschaften("sgm", 2027, ligen) { gruppe("Chur 1") } }
  end

  def test_gruppe_ohne_teams_wird_uebersprungen
    ligen = [{ "short" => "3RL", "title" => "3. Regionalliga", "groups" => [{ "short" => "S", "title" => "Zone S" }, { "short" => "T", "title" => "Zone T" }] }]
    seiten = { "https://swisschess.ch/de/t/sgm/2027/3RL/S" => {} }
    liste = nil
    _, stderr = capture_io { liste = mannschaften("sgm", 2027, ligen) { |url| seiten.fetch(url) { gruppe("St. Gallen 3") } } }
    assert_equal [3], liste.map(&:nummer)
    assert_match "Gruppe übersprungen", stderr
  end

  def test_nur_gruppen_ohne_teams
    ligen = [{ "short" => "1BL", "title" => "1. Bundesliga", "groups" => [{ "short" => "1BL", "title" => "1. Bundesliga" }] }]
    fehler = nil
    capture_io { fehler = assert_raises(Fehler) { mannschaften("sgm", 2027, ligen) { {} } } }
    assert_match "1 Gruppe führt noch keine Teams", fehler.message
  end

  def test_gruppe_vor_der_ersten_runde_nennt_teams_aus_den_paarungen
    state = { "ssb_group-1" => [{ "round" => { "title" => "1. Runde" }, "team_home" => { "title" => "St. Gallen 3 " },
                                  "team_guest" => { "title" => "Buchs 1" }, "game_results" => [] }] }
    assert_equal ["St. Gallen 3", "Buchs 1"], teamnamen(state, "u")
  end

  def test_seite_nennt_gruppe_und_platzhalter
    text = seite("sgm", 2027, Mannschaft.new(nummer: 3, liga: "3RL", gruppe: "T", text: "3. Regionalliga, Zone T"))
    assert_includes text, 'liga="3RL" gruppe="T" text="3. Regionalliga, Zone T"'
    assert_includes text, "# St. Gallen 3\n"
    assert_includes text, "tabelle.html wettbewerb=\"sgm\" jahr=2027 team=3"
    assert_includes text, PLATZHALTER
  end

  def test_menue_zeigt_auf_neue_saison
    config = "    - SMM: \"smm/2026/sg1\"\n    - SGM: \"sgm/2026/sg1\"\n"
    assert_equal "    - SMM: \"smm/2026/sg1\"\n    - SGM: \"sgm/2027/sg1\"\n", menue(config, "sgm", 2027)
    assert_raises(Fehler) { menue("", "sgm", 2027) }
  end

  def test_vergleich_mit_den_seiten
    liste = [Mannschaft.new(nummer: 1, liga: "2BL", gruppe: "B", text: "2. Bundesliga, Zone B"),
             Mannschaft.new(nummer: 2, liga: "1RL", gruppe: "D", text: "1. Regionalliga, Zone D"),
             Mannschaft.new(nummer: 3, liga: "3RL", gruppe: "T", text: "3. Regionalliga, Zone T")]
    seiten = [Team.new(wettbewerb: "sgm", jahr: 2027, nummer: 1, liga: "2BL", gruppe: "B"),
              Team.new(wettbewerb: "sgm", jahr: 2027, nummer: 2, liga: "1RL", gruppe: "A"),
              Team.new(wettbewerb: "sgm", jahr: 2027, nummer: 5, liga: "3RL", gruppe: "S")]
    zeilen = vergleich("sgm", 2027, liste, seiten)
    assert_equal [true, false, true, false], zeilen.map(&:last)
    assert_match "Seite: ok", zeilen[0][0]
    assert_match "abweichend: Seite hat 1RL/A", zeilen[1][0]
    assert_match "keine Seite", zeilen[2][0]
    assert_match "St. Gallen 5: Seite ohne Mannschaft", zeilen[3][0]
  end
end
