# frozen_string_literal: true

# Tests for script/lib/aktuelle_saison.rb, script/check's check of the menu and info page links. Each test
# builds a small site in a temporary directory. Run: ruby test/aktuelle_saison_test.rb (script/check runs it).

require "minitest/autorun"
require "tmpdir"
require "fileutils"
require_relative "../script/lib/aktuelle_saison"

class AktuelleSaisonTest < Minitest::Test
  BERICHTE = %w[smm/2025/sg1/bericht-r9 smm/2026/sg1/bericht-r1 sgm/2027/sg2/bericht-r1].freeze

  def problems(berichte: BERICHTE, menue: { smm: 2026, sgm: 2027 }, info: { smm: [2026, 2026], sgm: [2027, 2027] }, zusatz: "")
    dateien = berichte.to_h { |b| ["_includes/#{b}.md", ""] }
    # Pages of a drawn Saison without a Rundenbericht.
    dateien["smm/2027/sg1/index.md"] = ""
    dateien["_config.yml"] = menue.map { |w, jahr| "    - #{w.upcase}: \"#{w}/#{jahr}/sg1\"\n" }.join
    dateien["info/index.md"] = info.flat_map { |w, jahre| jahre.each_with_index.map { |j, i| "- [St. Gallen #{i + 1}](../#{w}/#{j}/sg#{i + 1}): Name\n" } }.join + zusatz
    Dir.mktmpdir do |dir|
      dateien.each do |pfad, text|
        FileUtils.mkdir_p(File.join(dir, File.dirname(pfad)))
        File.write(File.join(dir, pfad), text)
      end
      AktuelleSaison.problems(dir)
    end
  end

  def test_links_auf_die_aktuelle_saison_bestehen
    assert_empty problems
  end

  def test_menue_zu_frueh_umgestellt
    assert_equal ["_config.yml: Menüeintrag SMM: verlinkt 2027, die aktuelle Saison ist 2026"], problems(menue: { smm: 2027, sgm: 2027 })
  end

  def test_umstellung_nach_dem_ersten_rundenbericht_einer_mannschaft_vergessen
    assert_equal ["_config.yml: Menüeintrag SMM: verlinkt 2026, die aktuelle Saison ist 2027",
                  "info/index.md: Teamcaptains SMM: verlinkt 2026, die aktuelle Saison ist 2027"],
                 problems(berichte: BERICHTE + ["smm/2027/sg3/bericht-r1"])
  end

  def test_nur_ein_teil_der_liste_umgestellt
    assert_equal ["info/index.md: Teamcaptains SGM: verlinkt 2026, 2027, die aktuelle Saison ist 2027"],
                 problems(info: { smm: [2026], sgm: [2027, 2026] })
  end

  def test_alte_saison_in_anderer_schreibweise
    ["/sgm/2026/sg3", "../sgm/2026/sg3/", "https://www.schachklub-sg.ch/sgm/2026/sg3"].each do |ziel|
      assert_equal ["info/index.md: Teamcaptains SGM: verlinkt 2026, 2027, die aktuelle Saison ist 2027"],
                   problems(zusatz: "- [St. Gallen 3](#{ziel}): Name\n"), ziel
    end
  end

  def test_wettbewerb_ohne_rundenbericht_wird_uebersprungen
    assert_empty problems(berichte: %w[smm/2026/sg1/bericht-r1], menue: { smm: 2026 }, info: { smm: [2026] })
  end

  def test_fehlende_links_fallen_auf
    assert_equal ["_config.yml: Menüeintrag SGM: kein Link gefunden, die aktuelle Saison ist 2027",
                  "info/index.md: Teamcaptains SMM: kein Link gefunden, die aktuelle Saison ist 2026"].sort,
                 problems(menue: { smm: 2026 }, info: { sgm: [2027] }).sort
  end
end
