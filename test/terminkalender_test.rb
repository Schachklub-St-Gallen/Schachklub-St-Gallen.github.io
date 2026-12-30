# frozen_string_literal: true

# Tests for script/lib/terminkalender.rb, script/check's check that the Terminkalender and the
# Jahreskalender agree. Each test builds a small site in a temporary directory.
# Run: ruby test/terminkalender_test.rb (script/check runs it).

require "minitest/autorun"
require "tmpdir"
require "fileutils"
require_relative "../script/lib/terminkalender"

class TerminkalenderTest < Minitest::Test
  KOPF = "| Datum | Zeit | Ort | Veranstaltung |\n| --- | :---: | :---: | :---: |\n"
  ARCHIV = "## Vergangene Terminkalender\n\n- [2026](/terminkalender/2026)\n"

  FREI = "| Mo 11.01 | 19:45 Uhr | Tschudiwies | Freier Spieleabend |"
  BLITZ = "| Mo 18.01 | 19:45 Uhr | Tschudiwies | Blitzturnier |"
  SGM = "| Sa 23.01 | 14:00 Uhr | divers | SGM (SG1 - Chur) |"

  # A calendar page from { "Januar 2027" => [row, ...] }.
  def seite(monate)
    "---\nlayout: page\n---\n\n" + monate.map { |monat, zeilen| "## #{monat}\n\n#{KOPF}#{zeilen.join("\n")}\n\n" }.join + ARCHIV
  end

  # The problems of a site with this Terminkalender and these Jahreskalender ({ 2027 => page }).
  def problems(terminkalender, jahreskalender)
    Dir.mktmpdir do |dir|
      seiten = { "terminkalender" => terminkalender }
      jahreskalender.each { |jahr, text| seiten["terminkalender/#{jahr}"] = text }
      seiten.each do |ordner, text|
        FileUtils.mkdir_p(File.join(dir, ordner))
        File.write(File.join(dir, ordner, "index.md"), text)
      end
      Terminkalender.problems(dir)
    end
  end

  # Both pages with only January 2027.
  def januar(terminkalender, jahreskalender)
    problems(seite("Januar 2027" => terminkalender), 2027 => seite("Januar 2027" => jahreskalender))
  end

  def test_uebereinstimmende_seiten_bestehen
    assert_empty januar([FREI, BLITZ, SGM], [FREI, BLITZ, SGM])
  end

  def test_veranstaltung_nur_im_jahreskalender_geaendert
    assert_equal ["terminkalender/2027/index.md: 18.01.2027: Terminkalender «Mo 18.01 | 19:45 Uhr | Tschudiwies | Blitzturnier», " \
                  "Jahreskalender «Mo 18.01 | 19:45 Uhr | Tschudiwies | Rapidturnier»"],
                 januar([FREI, BLITZ], [FREI, BLITZ.sub("Blitz", "Rapid")])
  end

  def test_zeit_nur_im_terminkalender_geaendert
    assert_equal ["terminkalender/2027/index.md: 18.01.2027: Terminkalender «Mo 18.01 | 19:00 Uhr | Tschudiwies | Blitzturnier», " \
                  "Jahreskalender «Mo 18.01 | 19:45 Uhr | Tschudiwies | Blitzturnier»"],
                 januar([BLITZ.sub("19:45", "19:00")], [BLITZ])
  end

  def test_rote_markierung_nur_auf_einer_seite
    rot = '<span style="color:red">Blitzturnier</span>'
    assert_equal ["terminkalender/2027/index.md: 18.01.2027: Terminkalender «Mo 18.01 | 19:45 Uhr | Tschudiwies | #{rot}», " \
                  "Jahreskalender «Mo 18.01 | 19:45 Uhr | Tschudiwies | Blitzturnier»"],
                 januar([BLITZ.sub("Blitzturnier", rot)], [BLITZ])
  end

  def test_nur_die_ausrichtung_der_tabelle_verschieden
    assert_empty januar([BLITZ], ["|Mo 18.01|  19:45  Uhr |  Tschudiwies  |      Blitzturnier   |  "])
  end

  def test_termin_fehlt_im_jahreskalender
    assert_equal ["terminkalender/2027/index.md: 18.01.2027: fehlt, Terminkalender «Mo 18.01 | 19:45 Uhr | Tschudiwies | Blitzturnier»"],
                 januar([FREI, BLITZ, SGM], [FREI, SGM])
  end

  def test_zusaetzlicher_termin_am_selben_datum_im_jahreskalender
    assert_equal ["terminkalender/index.md: 23.01.2027: fehlt, Jahreskalender «Sa 23.01 | 10:00 Uhr | Tschudiwies | Jugendturnier»"],
                 januar([FREI, SGM], [FREI, "| Sa 23.01 | 10:00 Uhr | Tschudiwies | Jugendturnier |", SGM])
  end

  def test_zwei_termine_am_selben_datum_werden_einzeln_verglichen
    jugend = "| Sa 23.01 | 10:00 Uhr | Tschudiwies | Jugendturnier |"
    assert_empty januar([SGM, jugend], [jugend, SGM])
    assert_equal ["terminkalender/2027/index.md: 23.01.2027: Terminkalender «Sa 23.01 | 14:00 Uhr | divers | SGM (SG1 - Chur)», " \
                  "Jahreskalender «Sa 23.01 | 13:00 Uhr | divers | SGM (SG1 - Chur)»"],
                 januar([SGM, jugend], [jugend, SGM.sub("14:00", "13:00")])
  end

  def test_doppelt_eingetragener_termin_faellt_auf
    assert_equal ["terminkalender/2027/index.md: 11.01.2027: fehlt, Terminkalender «Mo 11.01 | 19:45 Uhr | Tschudiwies | Freier Spieleabend»"],
                 januar([FREI, FREI], [FREI])
  end

  def test_termin_nur_im_jahreskalender_zwischen_terminen_des_terminkalenders
    assert_equal ["terminkalender/index.md: 18.01.2027: fehlt, Jahreskalender «Mo 18.01 | 19:45 Uhr | Tschudiwies | Blitzturnier»"],
                 januar([FREI, SGM], [FREI, BLITZ, SGM])
  end

  def test_vergangene_termine_nur_im_jahreskalender
    assert_empty problems(seite("Januar 2027" => [BLITZ]),
                          2026 => seite("Dezember 2026" => [WEIHNACHT]), 2027 => seite("Januar 2027" => [FREI, BLITZ]))
  end

  WEIHNACHT = "| Mo 14.12 | 19:45 Uhr | Tschudiwies | Weihnachtsrapid |"

  def test_jahreswechsel_vergleicht_mit_dem_jahreskalender_des_jahres
    haupt = seite("Dezember 2026" => [WEIHNACHT], "Januar 2027" => [FREI])
    assert_empty problems(haupt, 2026 => seite("Dezember 2026" => [WEIHNACHT]), 2027 => seite("Januar 2027" => [FREI]))
    assert_equal ["terminkalender/2026/index.md: 14.12.2026: fehlt, Terminkalender «Mo 14.12 | 19:45 Uhr | Tschudiwies | Weihnachtsrapid»"],
                 problems(haupt, 2026 => seite("November 2026" => []), 2027 => seite("Dezember 2027" => [], "Januar 2027" => [FREI]))
  end

  def test_abschnitt_eines_anderen_jahres_im_jahreskalender_zaehlt_nicht
    haupt = seite("Dezember 2026" => [WEIHNACHT], "Januar 2027" => [FREI])
    assert_empty problems(haupt, 2026 => seite("Dezember 2026" => [WEIHNACHT], "Januar 2027" => [FREI.sub("Freier Spieleabend", "Vortrag"), BLITZ]),
                                 2027 => seite("Januar 2027" => [FREI]))
  end

  def test_jahreskalender_reicht_weiter_als_der_terminkalender
    jahr = seite("Januar 2027" => [FREI, BLITZ, SGM], "Februar 2027" => ["| Mo 01.02 | - | - | (Winterferien, kein Klubbetrieb) |", "| Mo 08.02 | 19:45 Uhr | Tschudiwies | Freier Spieleabend |"])
    assert_equal ["terminkalender/index.md: endet am 11.01.2027, im Januar 2027 fehlen Termine ab 18.01.2027 (terminkalender/2027/index.md)",
                  "terminkalender/index.md: endet am 11.01.2027, im Februar 2027 fehlen Termine ab 01.02.2027 (terminkalender/2027/index.md)"],
                 problems(seite("Januar 2027" => [FREI]), 2027 => jahr)
  end

  def test_jahreskalender_des_naechsten_jahres_fehlt_im_terminkalender
    assert_equal ["terminkalender/index.md: endet am 14.12.2026, im Januar 2027 fehlen Termine ab 11.01.2027 (terminkalender/2027/index.md)"],
                 problems(seite("Dezember 2026" => [WEIHNACHT]),
                          2026 => seite("Dezember 2026" => [WEIHNACHT]), 2027 => seite("Januar 2027" => [FREI, BLITZ]))
  end

  def test_fehlender_jahreskalender
    assert_equal ["terminkalender/2027/index.md: fehlt, der Terminkalender enthält Termine von 2027"],
                 problems(seite("Dezember 2026" => [WEIHNACHT], "Januar 2027" => [FREI, BLITZ]), 2026 => seite("Dezember 2026" => [WEIHNACHT]))
  end

  def test_terminkalender_ohne_termine
    assert_equal ["terminkalender/index.md: keine Termine gefunden («## <Monat> <Jahr>» mit Tabelle)"], januar([], [FREI])
  end

  def test_zeile_ohne_lesbares_datum_faellt_auf
    zeile = "| 18. Januar | 19:45 Uhr | Tschudiwies | Blitzturnier |"
    assert_equal ["terminkalender/index.md: kein Datum wie «Mo 04.01» in «18. Januar | 19:45 Uhr | Tschudiwies | Blitzturnier»"], januar([FREI, zeile], [FREI])
    assert_equal ["terminkalender/2027/index.md: kein Datum wie «Mo 04.01» in «18. Januar | 19:45 Uhr | Tschudiwies | Blitzturnier»"], januar([FREI], [FREI, zeile])
  end

  def test_schreibweise_der_echten_seiten
    zeile = "| <nobr>Mo 11.01</nobr> | <nobr>19:45 Uhr</nobr> | Tschudiwies | Freier Spieleabend |"
    haupt = seite("Januar 2027" => [zeile])
    assert_empty problems(haupt, 2027 => haupt.sub("## Januar", "### Januar"))
    assert_equal ["terminkalender/2027/index.md: 11.01.2027: fehlt, Terminkalender «<nobr>Mo 11.01</nobr> | <nobr>19:45 Uhr</nobr> | Tschudiwies | Freier Spieleabend»"],
                 problems(haupt, 2027 => seite("Januar 2027" => []))
  end

  def test_tabelle_unter_einer_anderen_ueberschrift_zaehlt_nicht
    assert_empty problems(seite("Januar 2027" => [FREI], "Turniere" => [BLITZ]), 2027 => seite("Januar 2027" => [FREI]))
  end
end
