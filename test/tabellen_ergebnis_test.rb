# frozen_string_literal: true

# Tests for script/tabellen-ergebnis, which decides what the Zwischentabellen workflow does after script/tabellen.
# Run: ruby test/tabellen_ergebnis_test.rb (script/check runs it).

require "minitest/autorun"
require "tmpdir"
load File.expand_path("../script/tabellen-ergebnis", __dir__)

class TabellenErgebnisTest < Minitest::Test
  # Runs main for the exit status, with a report holding aenderungen (none written when nil).
  def ausgabe(status, aenderungen, exit_status: 0)
    Dir.mktmpdir do |dir|
      datei = File.join(dir, "bericht.json")
      File.write(datei, JSON.generate(aenderungen: aenderungen)) if aenderungen
      out, = capture_io { assert_equal exit_status, main(["--status", status.to_s, "--bericht", datei]) }
      out
    end
  end

  def test_geaenderte_tabellen
    assert_equal "status=0\nergebnis=geaendert\n", ausgabe(0, ["SGM 2027 St. Gallen 1"])
    assert_equal "status=2\nergebnis=geaendert\n", ausgabe(2, ["SGM 2027 St. Gallen 1"])
  end

  def test_keine_aenderung
    assert_equal "status=0\nergebnis=unveraendert\n", ausgabe(0, [])
    assert_equal "status=2\nergebnis=unveraendert\n", ausgabe(2, [])
  end

  def test_anderer_fehler_auch_wenn_einzelne_tabellen_geaendert_sind
    assert_equal "status=1\nergebnis=fehler\n", ausgabe(1, ["SGM 2027 St. Gallen 1"])
  end

  def test_absturz_vor_dem_bericht
    assert_equal "status=1\nergebnis=fehler\n", ausgabe(1, nil)
  end

  def test_fehlender_bericht_nach_erfolg_endet_mit_1
    assert_equal "", ausgabe(0, nil, exit_status: 1)
  end

  def test_falscher_aufruf_endet_mit_2
    [[], %w[--status 0], %w[--status x --bericht b], %w[--status 0 --bericht b c]].each do |argv|
      capture_io { assert_equal 2, main(argv.dup), argv.inspect }
    end
  end
end
