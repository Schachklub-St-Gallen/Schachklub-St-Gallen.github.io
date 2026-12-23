# frozen_string_literal: true

# Tests for script/lint's bash 3.2 / macOS check (CODING_STANDARDS.md rule 6), on scripts written here.
# Needs shellcheck and actionlint, like script/lint; without them it is skipped, or fails when
# LINT_REQUIRED is set (.github/workflows/ci.yml).
# Run: ruby test/lint_test.rb (script/check runs it).

require "minitest/autorun"
require "open3"
require "tmpdir"

class LintTest < Minitest::Test
  SCRIPT = File.expand_path("../script/lint", __dir__)

  def setup
    %w[actionlint shellcheck].each do |tool|
      next if system("command -v #{tool} > /dev/null", exception: false)

      ENV["LINT_REQUIRED"] ? flunk("#{tool} fehlt") : skip("#{tool} fehlt")
    end
  end

  # Runs script/lint on a bash script holding zeile; returns its output and exit status.
  def lint(zeile)
    Dir.mktmpdir do |dir|
      datei = File.join(dir, "probe")
      File.write(datei, "#!/usr/bin/env bash\nset -euo pipefail\nf=$1\n#{zeile}\n")
      out, status = Open3.capture2e(SCRIPT, datei)
      [out, status.exitstatus]
    end
  end

  def test_bash4_und_gnu_zeilen_fallen_auf
    ["echo \"${f,,}\"", "echo \"${f^^}\"", "declare -A m=([a]=1) && echo \"${m[a]}\"", "mapfile -t a < \"$f\"",
     "readarray -t a < \"$f\"", "t=$(mktemp --suffix .png) && echo \"$t\"", "sed -i 's/a/b/' \"$f\"",
     "sed -i '' 's/a/b/' \"$f\"", "sed -Ei 's/a/b/' \"$f\""].each do |zeile|
      out, status = lint(zeile)
      assert_equal 1, status, zeile
      assert_match "rule 6", out, zeile
    end
  end

  def test_portable_zeilen_und_kommentare_bestehen
    ["sed -i.bak 's/a/b/' \"$f\"", "sed -n p \"$f\"", "grep -i x \"$f\"", "echo \"${f}\"",
     "echo \"$f\"\n  # sed -i 's/a/b/' in einer Kommentarzeile"].each do |zeile|
      out, status = lint(zeile)
      assert_equal 0, status, "#{zeile}\n#{out}"
    end
  end

  def test_shellcheck_befunde_fallen_auf
    out, status = lint("echo $f")
    assert_equal 1, status
    assert_match "SC2086", out
  end
end
