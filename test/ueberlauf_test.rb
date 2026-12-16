# frozen_string_literal: true

# Tests for script/ueberlauf, on a site built here: small pages with and without a .results-table.
# Needs Chrome; without it, the tests are skipped (CI's ubuntu runner has it).
# Run: ruby test/ueberlauf_test.rb (script/check runs it).

require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"

class UeberlaufTest < Minitest::Test
  SCRIPT = File.expand_path("../script/ueberlauf", __dir__)

  # A Rangliste box <box> px wide around a table <tabelle> px wide.
  def rangliste(box, tabelle)
    %(<!DOCTYPE html><html><body style="margin:0"><div class="results-table" style="width:#{box}px;overflow-x:auto">) +
      %(<table style="width:#{tabelle}px"><tr><td>1</td></tr></table></div></body></html>)
  end

  def ueberlauf(seiten)
    Dir.mktmpdir do |dir|
      seiten.each do |pfad, html|
        FileUtils.mkdir_p(File.join(dir, pfad))
        File.write(File.join(dir, pfad, "index.html"), html)
      end
      out, status = Open3.capture2e(SCRIPT, "--site", dir)
      skip "no Chrome" if out.include?("no Chrome found")
      [status.exitstatus, out]
    end
  end

  def test_fails_on_a_rangliste_that_scrolls_sideways_and_names_it_at_both_widths
    status, out = ueberlauf("passt" => rangliste(700, 600), "breit" => rangliste(300, 600),
                            "ohne" => %(<!DOCTYPE html><p>Text</p>))
    assert_equal 1, status, out
    assert_includes out, "1280 px: script/screenshot: /breit/: .results-table box 1 is 600 px wide but shows 300 px"
    assert_includes out, "1200 px: script/screenshot: /breit/:"
    refute_includes out, "/passt/:"
    assert_includes out, "Seiten geprüft: 2, Warnungen: 2"
  end

  def test_passes_when_every_rangliste_fits
    status, out = ueberlauf("passt" => rangliste(700, 600))
    assert_equal 0, status, out
    assert_includes out, "Seiten geprüft: 1, Warnungen: 0"
  end

  def test_rejects_unknown_arguments
    _, status = Open3.capture2e(SCRIPT, "--breite", "800")
    assert_equal 2, status.exitstatus
  end
end
