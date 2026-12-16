# frozen_string_literal: true

# Tests for script/screenshot, on a site built here: pages of known height, no Jekyll build.
# Needs Chrome; without it, the tests that shoot are skipped (CI's ubuntu runner has it).
# Run: ruby test/screenshot_test.rb (script/check runs it).

require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"

class ScreenshotTest < Minitest::Test
  SCRIPT = File.expand_path("../script/screenshot", __dir__)

  def seite(hoehe)
    %(<!DOCTYPE html><html><body style="margin:0"><div style="height:#{hoehe}px"></div></body></html>)
  end

  # A Rangliste box <box> px wide around a 600 px table; versteckt: in a tab not shown.
  def rangliste(box, versteckt: false)
    %(<div class="results-table" style="width:#{box}px;overflow-x:auto#{";display:none" if versteckt}">) +
      %(<table style="width:600px"><tr><td>1</td></tr></table></div>)
  end

  def html(inhalt)
    %(<!DOCTYPE html><html><body style="margin:0">#{inhalt}</body></html>)
  end

  def screenshot(*args)
    Dir.mktmpdir do |dir|
      site = File.join(dir, "site")
      { "2026-12-07-probe" => seite(3000), "turniere" => seite(1200),
        "breit" => html(rangliste(300, versteckt: true) + rangliste(700) + rangliste(300)),
        "ruhig" => html(rangliste(300, versteckt: true) + rangliste(700)),
        "ueberbreit" => html(%(<div style="width:2000px">x</div>)) }.each do |pfad, html|
        FileUtils.mkdir_p(File.join(site, pfad))
        File.write(File.join(site, pfad, "index.html"), html)
      end
      ziel = File.join(dir, "bild.png")
      out, status = Open3.capture2e(SCRIPT, "--site", site, *args, ziel)
      skip "no Chrome" if out.include?("no Chrome found")
      size = File.exist?(ziel) ? File.binread(ziel, 24)[16, 8].unpack("NN") : nil
      [status.exitstatus, out, size]
    end
  end

  def test_shoots_a_post_as_tall_as_its_page
    status, out, size = screenshot("_posts/2026-12-07-probe.md")
    assert_equal 0, status, out
    assert_equal [1280, 3000], size
    assert_equal "", out.lines.reject { |l| l.include?(": 1280x") }.join, "output besides the image line"
  end

  def test_shoots_a_url_path
    status, out, size = screenshot("/turniere/")
    assert_equal 0, status, out
    assert_equal [1280, 1200], size
  end

  def test_shoots_at_the_width_given
    status, out, size = screenshot("--breite", "800", "/turniere/")
    assert_equal 0, status, out
    assert_equal 800, size[0]
  end

  def test_rejects_a_width_headless_chrome_cannot_lay_out
    _, status = Open3.capture2e(SCRIPT, "--breite", "375", "/turniere/", "bild.png")
    assert_equal 2, status.exitstatus
  end

  def test_warns_about_a_rangliste_that_scrolls_sideways
    status, out, size = screenshot("/breit/")
    assert_equal 0, status, out
    assert_includes out, "/breit/: .results-table box 2 is 600 px wide but shows 300 px (x 0-300)"
    assert_equal 1, out.scan("scrolls sideways").size, out
    refute_nil size
  end

  def test_warns_about_a_page_wider_than_the_window
    status, out, = screenshot("/ueberbreit/")
    assert_equal 0, status, out
    assert_includes out, "/ueberbreit/ is 2000 px wide, wider than the 1280 px window"
  end

  def test_stays_quiet_about_hidden_and_fitting_ranglisten
    status, out, = screenshot("/ruhig/")
    assert_equal 0, status, out
    refute_includes out, "scrolls sideways"
  end

  def test_fails_on_a_page_the_site_does_not_have
    status, out, size = screenshot("/gibtsnicht/")
    assert_equal 1, status
    assert_includes out, "/gibtsnicht/: not found"
    assert_nil size
  end

  def test_rejects_a_page_that_is_neither_post_nor_path
    _, status = Open3.capture2e(SCRIPT, "turniere", "bild.png")
    assert_equal 2, status.exitstatus
  end
end
