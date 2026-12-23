# frozen_string_literal: true

# Tests for script/pr's issue check, in a throwaway clone with a local origin and a fake gh.
# Run: ruby test/pr_test.rb (script/check runs it).

require "minitest/autorun"
require "fileutils"
require "open3"
require "tmpdir"

class PrTest < Minitest::Test
  SCRIPT = File.expand_path("../script/pr", __dir__)

  # Open issues as gh's --jq @tsv prints them: number, title, body (newlines escaped as \n).
  ISSUES = [
    "19\tFührungsliste-Links sind kaputt\tDie Links in `_includes/resultate.html` geben 404.\\nMehr dazu.",
    "25\tZwischentabellen automatisch\tEine Action führt `script/tabellen` aus.",
    "40\tStartseite der Turniere\tIn `turniere/index.html` fehlt ein Link.",
    "41\tTippfehler in seite.md\tSiehe Titel.",
    "42\tLeere Zeile\tErste Zeile.\\nzeile.html zeigt nichts.",
    "43\tSpalten in breit.html\tFertig, wenn `script/check` grün ist."
  ].join("\n")

  def setup
    @dir = Dir.mktmpdir
    # Global and system git config (signing, hooks) stay out of the throwaway repos.
    @git_env = { "GIT_CONFIG_GLOBAL" => File::NULL, "GIT_CONFIG_NOSYSTEM" => "1" }
    git = lambda do |*args, chdir:|
      Open3.capture2e(@git_env, "git", *args, chdir: chdir).tap { |o, s| raise o unless s.success? }
    end
    origin = File.join(@dir, "origin.git")
    @repo = File.join(@dir, "repo")
    git.call("init", "--quiet", "--bare", "--initial-branch=master", origin, chdir: @dir)
    git.call("init", "--quiet", "--initial-branch=master", @repo, chdir: @dir)
    git.call("config", "user.email", "test@example.com", chdir: @repo)
    git.call("config", "user.name", "Test", chdir: @repo)
    FileUtils.mkdir_p(File.join(@repo, "_includes"))
    File.write(File.join(@repo, "_includes/resultate.html"), "alt\n")
    File.write(File.join(@repo, "andere.html"), "alt\n")
    FileUtils.mkdir_p(File.join(@repo, "script"))
    %w[index.html seite.md zeile.html breit.html script/check].each { |datei| File.write(File.join(@repo, datei), "alt\n") }
    git.call("add", ".", chdir: @repo)
    git.call("commit", "--quiet", "-m", "Anfang", chdir: @repo)
    git.call("remote", "add", "origin", origin, chdir: @repo)
    git.call("push", "--quiet", "origin", "master", chdir: @repo)
    git.call("switch", "--quiet", "-c", "fix", chdir: @repo)
    @git = git

    bin = File.join(@dir, "bin")
    FileUtils.mkdir_p(bin)
    File.write(File.join(@dir, "issues.tsv"), ISSUES)
    File.write(File.join(bin, "gh"), <<~SH)
      #!/usr/bin/env bash
      case "$1 $2" in
        "issue list") cat "#{@dir}/issues.tsv" ;;
        "pr create")
          echo "PR CREATED $*"
          # Show the body gh gets from a body file, "-" being stdin.
          prev=""
          for arg in "$@"; do
            if [[ "$prev" == --body-file ]]; then
              if [[ "$arg" == - ]]; then echo "BODY FILE: $(cat)"; else echo "BODY FILE: $(cat "$arg")"; fi
            fi
            prev=$arg
          done ;;
        *) echo "fake gh: unexpected $*" >&2; exit 3 ;;
      esac
    SH
    FileUtils.chmod(0o755, File.join(bin, "gh"))
    @env = @git_env.merge("PATH" => "#{bin}:#{ENV.fetch("PATH")}")
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def commit(datei, message)
    File.write(File.join(@repo, datei), "neu\n")
    @git.call("commit", "--quiet", "-am", message, chdir: @repo)
  end

  def pr(*args, stdin: "")
    out, status = Open3.capture2e(@env, SCRIPT, *args, chdir: @repo, stdin_data: stdin)
    [status.exitstatus, out]
  end

  def pushed?
    out, = Open3.capture2e(@git_env, "git", "ls-remote", "origin", "fix", chdir: @repo)
    !out.empty?
  end

  def test_stops_when_an_open_issue_names_a_changed_file
    commit("_includes/resultate.html", "Links reparieren")
    status, out = pr("--title", "Links", "--body", "Repariert die Links.")
    assert_equal 1, status, out
    assert_includes out, "#19"
    assert_includes out, "_includes/resultate.html"
    refute_includes out, "#25"
    refute_includes out, "PR CREATED"
    refute pushed?, "pushed although the check stopped"
  end

  def test_goes_ahead_when_the_body_names_the_issue
    commit("_includes/resultate.html", "Links reparieren")
    status, out = pr("--title", "Links", "--body", "Closes #19")
    assert_equal 0, status, out
    assert_includes out, "PR CREATED"
    assert pushed?
  end

  def test_goes_ahead_when_the_body_file_names_the_issue
    commit("_includes/resultate.html", "Links reparieren")
    body = File.join(@dir, "body.md")
    File.write(body, "Repariert die Links.\n\nRefs #19\n")
    status, out = pr("--title", "Links", "--body-file", body)
    assert_equal 0, status, out
    assert_includes out, "PR CREATED"
  end

  def test_a_body_from_stdin_is_checked_and_still_reaches_gh
    commit("_includes/resultate.html", "Links reparieren")
    status, out = pr("--title", "Links", "--body-file", "-", stdin: "Closes #19\n")
    assert_equal 0, status, out
    assert_includes out, "BODY FILE: Closes #19"
  end

  def test_stops_when_a_file_an_open_issue_names_is_renamed
    @git.call("mv", "_includes/resultate.html", "_includes/rangliste.html", chdir: @repo)
    @git.call("commit", "--quiet", "-m", "Umbenennen", chdir: @repo)
    status, out = pr("--title", "Umbenennen", "--body", "Neuer Name.")
    assert_equal 1, status, out
    assert_includes out, "#19"
  end

  def test_a_path_inside_a_longer_path_is_not_the_changed_file
    commit("index.html", "Startseite")
    status, out = pr("--title", "Startseite", "--body", "Nichts.")
    assert_equal 0, status, out
    assert_includes out, "PR CREATED"
  end

  def test_stops_when_an_issue_title_names_a_changed_file
    commit("seite.md", "Tippfehler")
    status, out = pr("--title", "Tippfehler", "--body", "Nichts.")
    assert_equal 1, status, out
    assert_includes out, "#41"
  end

  def test_stops_when_a_line_of_an_issue_starts_with_a_changed_file
    commit("zeile.html", "Zeile")
    status, out = pr("--title", "Zeile", "--body", "Nichts.")
    assert_equal 1, status, out
    assert_includes out, "#42"
  end

  def test_script_check_named_as_the_way_to_verify_does_not_stop
    commit("script/check", "Neue Prüfung")
    status, out = pr("--title", "Prüfung", "--body", "Nichts.")
    assert_equal 0, status, out
    assert_includes out, "PR CREATED"
  end

  def test_an_issue_that_names_script_check_still_stops_for_another_file
    commit("script/check", "Neue Prüfung")
    commit("breit.html", "Spalten")
    status, out = pr("--title", "Spalten", "--body", "Nichts.")
    assert_equal 1, status, out
    assert_includes out, "#43 Spalten in breit.html: breit.html\n"
  end

  def test_every_way_to_pass_the_body_is_checked
    commit("_includes/resultate.html", "Links reparieren")
    body = File.join(@dir, "kurz.md")
    File.write(body, "Refs #19\n")
    [["-b", "Closes #19"], ["-F", body], ["--body=Closes #19"], ["--body-file=#{body}"]].each do |form|
      status, out = pr("--title", "Links", *form)
      assert_equal 0, status, "#{form.inspect}: #{out}"
      assert_includes out, "PR CREATED"
    end
  end

  def test_goes_ahead_when_a_commit_names_the_issue
    commit("_includes/resultate.html", "Links reparieren\n\nCloses #19")
    status, out = pr("--title", "Links", "--body", "Repariert die Links.")
    assert_equal 0, status, out
    assert_includes out, "PR CREATED"
  end

  def test_a_longer_number_is_not_the_issue
    commit("_includes/resultate.html", "Links reparieren")
    status, out = pr("--title", "Links", "--body", "Siehe #190")
    assert_equal 1, status, out
    assert_includes out, "#19"
  end

  def test_no_issue_check_skips_the_check_and_is_not_passed_to_gh
    commit("_includes/resultate.html", "Links reparieren")
    status, out = pr("--no-issue-check", "--title", "Links", "--body", "Repariert die Links.")
    assert_equal 0, status, out
    assert_includes out, "PR CREATED"
    refute_includes out, "--no-issue-check"
  end

  def test_goes_ahead_when_no_open_issue_names_a_changed_file
    commit("andere.html", "Anderes")
    status, out = pr("--title", "Anderes", "--body", "Nichts.")
    assert_equal 0, status, out
    assert_includes out, "PR CREATED"
  end
end
