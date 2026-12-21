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
    "25\tZwischentabellen automatisch\tEine Action führt `script/tabellen` aus."
  ].join("\n")

  def setup
    @dir = Dir.mktmpdir
    git = ->(*args, chdir:) { Open3.capture2e("git", *args, chdir: chdir).tap { |o, s| raise o unless s.success? } }
    origin = File.join(@dir, "origin.git")
    @repo = File.join(@dir, "repo")
    git.call("init", "--quiet", "--bare", "--initial-branch=master", origin, chdir: @dir)
    git.call("init", "--quiet", "--initial-branch=master", @repo, chdir: @dir)
    git.call("config", "user.email", "test@example.com", chdir: @repo)
    git.call("config", "user.name", "Test", chdir: @repo)
    FileUtils.mkdir_p(File.join(@repo, "_includes"))
    File.write(File.join(@repo, "_includes/resultate.html"), "alt\n")
    File.write(File.join(@repo, "andere.html"), "alt\n")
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
        "pr create") echo "PR CREATED $*" ;;
        *) echo "fake gh: unexpected $*" >&2; exit 3 ;;
      esac
    SH
    FileUtils.chmod(0o755, File.join(bin, "gh"))
    @env = { "PATH" => "#{bin}:#{ENV.fetch("PATH")}" }
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def commit(datei, message)
    File.write(File.join(@repo, datei), "neu\n")
    @git.call("commit", "--quiet", "-am", message, chdir: @repo)
  end

  def pr(*args)
    out, status = Open3.capture2e(@env, SCRIPT, *args, chdir: @repo)
    [status.exitstatus, out]
  end

  def pushed?
    out, = Open3.capture2e("git", "ls-remote", "origin", "fix", chdir: @repo)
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
