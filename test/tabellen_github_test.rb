# frozen_string_literal: true

# Tests for script/tabellen-github, the bot PR and failure issue of the Zwischentabellen workflow,
# against a fake gh that answers from canned output and records every call.
# Run: ruby test/tabellen_github_test.rb (script/check runs it).

require "minitest/autorun"
require "json"
require "stringio"
load File.expand_path("../script/tabellen-github", __dir__)

class TabellenGithubTest < Minitest::Test
  TITEL = "Zwischentabellen: Aktualisierung fehlgeschlagen"

  # Answers each call with the first canned output whose key starts its arguments ("" when none does).
  class FakeGh
    attr_reader :aufrufe

    def initialize(antworten = {})
      @antworten = antworten
      @aufrufe = []
    end

    def call(*args, stdin: "")
      @aufrufe << [args, stdin]
      @antworten.find { |k, _| args.first(k.size) == k }&.last || ""
    end
  end

  def lauf(befehl, gh, stdin: "")
    out, = capture_io { assert_equal 0, main(befehl.split, gh: gh, stdin: StringIO.new(stdin)) }
    out
  end

  def issues(*liste) = { %w[issue list] => JSON.generate(liste) }

  def prs(*liste) = { %w[pr list] => JSON.generate(liste) }

  def test_issue_bearbeitet_das_offene_issue_mit_genau_diesem_titel
    gh = FakeGh.new(issues({ "number" => 3, "title" => "#{TITEL} (Test b)" }, { "number" => 7, "title" => TITEL }))
    out, = capture_io { main(["issue", "--titel", TITEL], gh: gh, stdin: StringIO.new("neu")) }
    assert_equal "7\n", out
    assert_equal [%w[issue edit 7 --body-file -], "neu"], gh.aufrufe.last
    refute_includes gh.aufrufe.first.first, "--search", "der Suchindex kennt ein eben geöffnetes Issue noch nicht"
  end

  def test_issue_oeffnet_ein_neues_mit_label_bug
    gh = FakeGh.new(issues({ "number" => 3, "title" => "#{TITEL} (Test b)" })
                      .merge(%w[issue create] => "https://github.com/o/r/issues/12\n"))
    out, = capture_io { main(["issue", "--titel", TITEL], gh: gh, stdin: StringIO.new("text")) }
    assert_equal "12\n", out
    assert_equal [["issue", "create", "--title", TITEL, "--body-file", "-", "--label", "bug"], "text"], gh.aufrufe.last
  end

  def test_issue_schliessen_schliesst_nur_ein_offenes
    gh = FakeGh.new(issues({ "number" => 7, "title" => TITEL }))
    capture_io { main(["issue-schliessen", "--titel", TITEL], gh: gh, stdin: StringIO.new("weg")) }
    assert_equal [%w[issue close 7 --comment weg], ""], gh.aufrufe.last

    gh = FakeGh.new(issues)
    capture_io { main(["issue-schliessen", "--titel", TITEL], gh: gh, stdin: StringIO.new("weg")) }
    assert_equal 1, gh.aufrufe.size
  end

  def test_pr_bearbeitet_den_offenen_pr_vom_branch
    gh = FakeGh.new(prs({ "number" => 9, "body" => "alt" }))
    lauf("pr --branch tabellen/automatisch --base master --titel T", gh, stdin: "neu")
    assert_equal ["pr", "list", "--head", "tabellen/automatisch", "--state", "open", "--json", "number,body"],
                 gh.aufrufe.first.first
    assert_equal [%w[pr edit 9 --title T --body-file -], "neu"], gh.aufrufe.last
  end

  def test_pr_oeffnet_einen_neuen_in_die_base
    gh = FakeGh.new(prs.merge(%w[pr create] => "https://github.com/o/r/pull/13\n"))
    assert_equal "https://github.com/o/r/pull/13\n", lauf("pr --branch tabellen/automatisch-b --base b --titel T", gh, stdin: "neu")
    assert_equal [%w[pr create --base b --head tabellen/automatisch-b --title T --body-file -], "neu"], gh.aufrufe.last
  end

  def test_pr_body_bearbeiten_und_schliessen_ohne_offenen_pr_tun_nichts
    gh = FakeGh.new(prs)
    assert_equal "", lauf("pr-body --branch b", gh)
    lauf("pr-bearbeiten --branch b", gh, stdin: "neu")
    lauf("pr-schliessen --branch b", gh, stdin: "weg")
    assert(gh.aufrufe.all? { |args, _| args.first(2) == %w[pr list] })
  end

  def test_pr_body_bearbeiten_und_schliessen_mit_offenem_pr
    gh = FakeGh.new(prs({ "number" => 9, "body" => "alt" }))
    assert_equal "alt", lauf("pr-body --branch b", gh)
    lauf("pr-bearbeiten --branch b", gh, stdin: "neu")
    assert_equal [%w[pr edit 9 --body-file -], "neu"], gh.aufrufe.last
    lauf("pr-schliessen --branch b", gh, stdin: "weg")
    assert_equal [%w[pr close 9 --comment weg], ""], gh.aufrufe.last
  end

  def test_falscher_aufruf_endet_mit_2
    _, err = capture_io { assert_equal 2, main(%w[pr --branch b], gh: FakeGh.new, stdin: StringIO.new) }
    assert_match "usage", err
    capture_io { assert_equal 2, main(%w[unbekannt], gh: FakeGh.new, stdin: StringIO.new) }
  end

  def test_gh_fehler_endet_mit_1
    gh = Object.new
    def gh.call(*) = raise("gh issue list failed (exit 1)")
    _, err = capture_io { assert_equal 1, main(["issue", "--titel", TITEL], gh: gh, stdin: StringIO.new) }
    assert_match "gh issue list failed", err
  end
end
