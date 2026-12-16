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

  def ueberlauf(seiten, schraegstrich = false)
    Dir.mktmpdir do |dir|
      seiten.each do |pfad, html|
        FileUtils.mkdir_p(File.join(dir, pfad))
        File.write(File.join(dir, pfad, "index.html"), html)
      end
      out, status = Open3.capture2e(SCRIPT, "--site", schraegstrich ? "#{dir}/" : dir)
      skip "no Chrome" if out.include?("no Chrome found")
      [status.exitstatus, out]
    end
  end

  def test_fails_on_a_rangliste_that_scrolls_sideways_and_names_it_at_both_widths
    status, out = ueberlauf("passt" => rangliste(700, 600), "breit" => rangliste(300, 600),
                            "ohne" => %(<!DOCTYPE html><p>Text</p>))
    assert_equal 1, status, out
    assert_includes out, "1280 px: script/screenshot: WARNUNG /breit/: .results-table box 1 is 600 px wide but shows 300 px"
    assert_includes out, "1200 px: script/screenshot: WARNUNG /breit/:"
    refute_includes out, "/passt/:"
    assert_includes out, "checked 2 pages: 2 warnings, 0 errors"
  end

  def test_fails_on_a_page_wider_than_the_window
    zu_breit = %(<!DOCTYPE html><html><body style="margin:0"><div class="results-table"></div>) +
               %(<div style="width:2000px">x</div></body></html>)
    status, out = ueberlauf("zubreit" => zu_breit)
    assert_equal 1, status, out
    assert_includes out, "1280 px: script/screenshot: WARNUNG /zubreit/ is 2000 px wide"
    assert_includes out, "checked 1 pages: 2 warnings, 0 errors"
  end

  def test_fails_and_counts_a_page_it_cannot_measure
    # A space in the folder name: the page's URL path does not resolve, so script/screenshot fails.
    status, out = ueberlauf("passt" => rangliste(700, 600), "a b" => rangliste(700, 600))
    assert_equal 1, status, out
    assert_includes out, "not found"
    assert_includes out, "checked 2 pages: 0 warnings, 2 errors"
  end

  def test_fails_on_a_site_without_any_rangliste
    status, out = ueberlauf("ohne" => %(<!DOCTYPE html><p>Text</p>))
    assert_equal 1, status, out
    assert_includes out, "no page with a .results-table"
  end

  def test_passes_when_every_rangliste_fits_also_with_a_trailing_slash
    [false, true].each do |schraegstrich|
      status, out = ueberlauf({ "passt" => rangliste(700, 600) }, schraegstrich)
      assert_equal 0, status, out
      assert_includes out, "checked 1 pages: 0 warnings, 0 errors"
    end
  end

  def test_rejects_unknown_arguments
    _, status = Open3.capture2e(SCRIPT, "--breite", "800")
    assert_equal 2, status.exitstatus
  end
end
