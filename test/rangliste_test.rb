# frozen_string_literal: true

# Tests for script/lib/rangliste.rb, behind script/rangliste. Each test builds a small Swiss-Manager
# export in the shape Swiss-Manager writes (widths, FED column, a header cell spanning each round).
# Run: ruby test/rangliste_test.rb (script/check runs it).

require "minitest/autorun"
require_relative "../script/lib/rangliste"

class RanglisteTest < Minitest::Test
  # Rang, SNr, Name, [[Gegner-Rang, Farbe, Resultat], ...], Punkte. Rang 1 and 2 drew; 3 was spielfrei,
  # then lost to 1.
  SPIELER = [
    ["1", "2", "Muster Anna", [%w[2 w &frac12;], %w[3 s 1]], "1&frac12;"],
    ["2", "1", "Beispiel Bruno", [%w[1 s &frac12;], %w[- - 1]], "1&frac12;"],
    ["3", "3", "Test Carla", [%w[- - 1], %w[1 w 0]], "1"]
  ].freeze

  def export(spieler = SPIELER, runden: true)
    kopf = %w[Rg. SNr Name Elo FED].map { |h| %(<td width="4%" align="right"><b>#{h}</b></td>) }
    kopf += (1..spieler.first[3].size).map { |r| %(<td colspan="3" width="3%" align="center"><b>#{r}.Rd.</b></td>) } if runden
    kopf << %(<td width="5%" align="center"><b>Pkte</b></td>)
    zeilen = spieler.map do |rg, snr, name, partien, punkte|
      zellen = [rg, snr, name, "1500", "SUI"]
      zellen += partien.flatten if runden
      zellen << punkte
      "<TR>\n" + zellen.map { |z| %(<td width="3%" align="center">#{z}</td>) }.join("\n") + "\n</tr>"
    end
    "<html><body><TABLE class=\"s1\">\n<TR class=g1b>\n#{kopf.join("\n")}\n</tr>\n#{zeilen.join("\n")}\n</TABLE></body></html>"
  end

  def test_writes_the_club_markup_without_fed_and_with_alternating_rows
    aus, probleme = Rangliste.umwandeln(export)
    assert_empty probleme
    assert aus.start_with?(%(<div class="results-table centered-table-large">\n))
    refute_includes aus, "FED"
    refute_includes aus, "SUI"
    refute_includes aus, "width"
    assert_equal %w[g1b g1 g2 g1], aus.scan(/class=(g\w+)/).flatten
    assert_includes aus, %(<td colspan="3" align="center"><b>1.Rd.</b></td>)
    assert_includes aus, %(<td align="center">1&frac12;</td>)
  end

  # Two players, spielfrei in each of <n> rounds.
  def spielfrei(n)
    [["1", "1", "Muster Anna", [%w[- - 1]] * n, n.to_s], ["2", "2", "Beispiel Bruno", [%w[- - 1]] * n, n.to_s]]
  end

  def test_nine_rounds_get_the_compact_class_eight_do_not
    aus9, probleme = Rangliste.umwandeln(export(spielfrei(9)))
    assert_empty probleme
    assert aus9.start_with?(%(<div class="results-table centered-table-large compact">\n))
    aus8, = Rangliste.umwandeln(export(spielfrei(8)))
    assert aus8.start_with?(%(<div class="results-table centered-table-large">\n))
  end

  def test_a_plain_rangliste_without_rounds_is_converted_unchecked
    aus, probleme = Rangliste.umwandeln(export(runden: false))
    assert_empty probleme
    assert_includes aus, "Test Carla"
  end

  def test_points_that_do_not_add_up_are_a_problem
    spieler = SPIELER.map(&:dup)
    spieler[2] = [*spieler[2][0, 4], "2"]
    _, probleme = Rangliste.umwandeln(export(spieler))
    assert_equal ["Test Carla (Rg. 3): Runden ergeben 1, Punkte-Spalte sagt 2"], probleme
  end

  def test_an_opponent_given_by_startnummer_is_a_problem
    spieler = SPIELER.map(&:dup)
    # Anna's first opponent written as Bruno's SNr 1 instead of his rank 2.
    spieler[0] = [*spieler[0][0, 3], [%w[1 w &frac12;], %w[3 s 1]], "1&frac12;"]
    _, probleme = Rangliste.umwandeln(export(spieler))
    assert(probleme.any? { |p| p.start_with?("Muster Anna (Rg. 1), 1. Runde") && p.include?("nicht die SNr") })
  end

  def test_results_that_do_not_complement_each_other_are_a_problem
    spieler = SPIELER.map(&:dup)
    spieler[2] = [*spieler[2][0, 3], [%w[- - 1], %w[1 w 1]], "2"]
    _, probleme = Rangliste.umwandeln(export(spieler))
    assert(probleme.any? { |p| p.start_with?("Test Carla (Rg. 3), 2. Runde") })
  end

  def test_a_row_with_missing_cells_is_rejected
    kaputt = export.sub(%(<td width="3%" align="center">SUI</td>\n), "")
    assert_raises(ArgumentError) { Rangliste.umwandeln(kaputt) }
  end
end
