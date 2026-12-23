# frozen_string_literal: true

# Tests how the steps of the Zwischentabellen workflow (.github/workflows/tabellen.yml) fit together: runs
# their run: blocks (with the workflow's shell:) and if: conditions as on master, in a throwaway repo with
# a bare origin. script/tabellen, script/check and script/ueberlauf are stubs, gh is a fake that keeps the
# open issue and records every call; script/tabellen-ergebnis, -texte and -github are the real ones. Not
# covered: the uses: steps, env: (BRANCH and ISSUE of a run from another branch) and whether GitHub grants
# the permissions.
# Needs jq. Run: ruby test/tabellen_workflow_test.rb (script/check runs it).

require "minitest/autorun"
require "fileutils"
require "json"
require "open3"
require "tmpdir"
require "yaml"

class TabellenWorkflowTest < Minitest::Test
  parallelize_me!

  ROOT = File.expand_path("..", __dir__)
  WORKFLOW = YAML.safe_load(File.read(File.join(ROOT, ".github/workflows/tabellen.yml")))
  STEPS = WORKFLOW["jobs"]["update"]["steps"]
  # The command Actions runs for a shell: value; without one, bash gets no pipefail.
  SHELLS = { nil => %w[bash -e], "bash" => %w[bash --noprofile --norc -eo pipefail] }.freeze
  ISSUE = "Zwischentabellen: Aktualisierung fehlgeschlagen"
  BRANCH = "tabellen/automatisch"
  AENDERUNG = "SGM 2027 St. Gallen 1: 2 → 3 Runden gespielt, Rang 4 → 2"
  SAISON_FEHLT = "SMM 2027: FEHLER: swisschess führt diese Saison, aber smm/2027/ fehlt"

  GH = <<~'BASH'
    #!/usr/bin/env bash
    # Fake gh: answers lists from issues.json and prs.json, records other calls and their stdin body.
    case "$1 $2" in
      "issue list") cat "$FAKE/issues.json"; exit ;;
      "pr list") cat "$FAKE/prs.json"; exit ;;
    esac
    echo "$1 $2" >> "$FAKE/aufrufe"
    if [ "$1 $2" = "$(cat "$FAKE/scheitert")" ]; then echo "gh: $1 $2 verboten" >&2; exit 1; fi
    case " $* " in *" --body-file - "*) cat > "$FAKE/$1-body" ;; esac
    if [ "$1 $2" = "issue create" ]; then
      printf '[{"number":12,"title":"%s"}]' "$4" > "$FAKE/issues.json"
      echo https://github.com/o/r/issues/12
    fi
  BASH

  Lauf = Struct.new(:rot, :aufrufe, :issue, :pr, :gepusht, keyword_init: true)

  # Runs the workflow. status: script/tabellen's exit status; geaendert: it changes a table; fehler: its
  # FEHLER lines; bericht: false when it crashes before the report; check: script/check passes;
  # scheitert: "push" or the gh call that fails; issue, pr: one is open before the run.
  def lauf(status: 0, geaendert: false, fehler: [], bericht: true, check: true, scheitert: "", issue: false, pr: false)
    Dir.mktmpdir do |dir|
      repo, fake, tmp = %w[repo fake tmp].map { |d| File.join(dir, d).tap { |p| FileUtils.mkdir_p(p) } }
      File.write(File.join(fake, "issues.json"), JSON.generate(issue ? [{ number: 7, title: ISSUE }] : []))
      File.write(File.join(fake, "prs.json"), JSON.generate(pr ? [{ number: 9, body: "> *Kopf*\n\n- alt\n" }] : []))
      File.write(File.join(fake, "scheitert"), scheitert)
      File.write(File.join(fake, "bericht.json"), JSON.generate(
        titel: geaendert ? "Zwischentabellen: SGM 2027 St. Gallen 1" : nil,
        aenderungen: geaendert ? [AENDERUNG] : [], hinweise: [], fehler: fehler
      ))
      programm(File.join(fake, "gh"), GH)
      repo_anlegen(repo, dir, status: status, geaendert: geaendert, bericht: bericht, check: check)
      env = {
        "PATH" => "#{fake}:#{ENV.fetch("PATH")}", "FAKE" => fake, "RUNNER_TEMP" => tmp, "GIT_CONFIG_GLOBAL" => File::NULL,
        "GH_REPO" => "o/r", "RUN_URL" => "https://l/1", "BASE" => "master", "BRANCH" => BRANCH, "ISSUE" => ISSUE,
        "PR_TITLE" => "Zwischentabellen aktualisieren"
      }
      sh(env, repo, "git remote set-url origin #{dir}/fehlt.git") if scheitert == "push"
      rot = steps_ausfuehren(env, repo, tmp)
      lesen = ->(name) { File.exist?(f = File.join(fake, name)) ? File.read(f) : "" }
      gepusht, = Open3.capture2e("git", "--git-dir", File.join(dir, "origin.git"), "log", "-1", "--format=%s", BRANCH, "--")
      Lauf.new(rot: rot, aufrufe: lesen.("aufrufe").lines(chomp: true), issue: lesen.("issue-body"), pr: lesen.("pr-body"),
               gepusht: gepusht.start_with?("fatal") ? nil : gepusht.chomp)
    end
  end

  def programm(datei, text)
    File.write(datei, text)
    File.chmod(0o755, datei)
  end

  def sh(env, dir, befehl)
    out, status = Open3.capture2e(env, "bash", "-euc", befehl, chdir: dir)
    assert status.success?, "#{befehl}\n#{out}"
  end

  def repo_anlegen(repo, dir, status:, geaendert:, bericht:, check:)
    FileUtils.mkdir_p([File.join(repo, "script/lib"), File.join(repo, "_data/tabellen")])
    %w[tabellen-ergebnis tabellen-texte tabellen-github lib/tabellen_status.rb].each do |f|
      FileUtils.cp(File.join(ROOT, "script", f), File.join(repo, "script", f), preserve: true)
    end
    File.write(File.join(repo, "_data/tabellen/sg1.yml"), "alt\n")
    programm(File.join(repo, "script/tabellen"), <<~BASH)
      #!/usr/bin/env bash
      #{"echo neu > _data/tabellen/sg1.yml" if geaendert}
      #{bericht ? 'cp "$FAKE/bericht.json" "$2"' : "echo Absturz >&2"}
      exit #{status}
    BASH
    programm(File.join(repo, "script/check"), "#!/usr/bin/env bash\necho check-ausgabe\nexit #{check ? 0 : 1}\n")
    programm(File.join(repo, "script/ueberlauf"), "#!/usr/bin/env bash\n")
    sh({ "GIT_CONFIG_GLOBAL" => File::NULL }, repo, <<~BASH)
      git init -q --bare #{dir}/origin.git
      git init -q -b master
      git add .
      git -c user.name=t -c user.email=t@example.com commit -qm start
      git remote add origin #{dir}/origin.git
    BASH
  end

  # Runs the run: steps in order as Actions does; returns whether the run ends red.
  def steps_ausfuehren(env, repo, tmp)
    outcome = Hash.new("")
    outputs = Hash.new("")
    rot = false
    STEPS.select { |s| s["run"] }.each do |step|
      id = step["id"]
      if rot || !bedingung(step["if"], outcome, outputs)
        outcome[id] = "skipped" if id
        next
      end
      ausgabe = File.join(tmp, "output")
      File.write(ausgabe, "")
      _, status = Open3.capture2e(env.merge("GITHUB_OUTPUT" => ausgabe), *shell(step), "-c",
                                  einsetzen(step["run"], outcome, outputs), chdir: repo)
      if id
        outcome[id] = status.success? ? "success" : "failure"
        File.readlines(ausgabe, chomp: true).each { |z| k, v = z.split("=", 2); outputs["#{id}.#{k}"] = v }
      end
      rot ||= !status.success? && !step["continue-on-error"]
    end
    rot
  end

  def shell(step)
    SHELLS.fetch(step["shell"] || WORKFLOW.dig("jobs", "update", "defaults", "run", "shell") || WORKFLOW.dig("defaults", "run", "shell"))
  end

  AUSDRUCK = /steps\.(\w+)\.(?:outcome|outputs\.(\w+))/

  def einsetzen(run, outcome, outputs)
    text = run.gsub(/\$\{\{ #{AUSDRUCK} \}\}/) { $2 ? outputs["#{$1}.#{$2}"] : outcome[$1] }
    refute_includes text, "${{", "dieser Test kennt nur Ausdrücke der Form steps.<id>.…"
    text
  end

  # Evaluates an if: of comparisons of step values with strings, joined by && and ||.
  def bedingung(text, outcome, outputs)
    return true if text.nil?

    ruby = text.gsub(AUSDRUCK) { ($2 ? outputs["#{$1}.#{$2}"] : outcome[$1]).inspect }
    assert_match(/\A(?:"\w*"|'\w*'|==|!=|&&|\|\||[() ])+\z/, ruby, "unbekannter Ausdruck in if: #{text}")
    eval(ruby) # rubocop:disable Security/Eval -- checked above: only strings and operators
  end

  def test_geaendert_oeffnet_den_pr
    l = lauf(geaendert: true)
    refute l.rot
    assert_equal ["pr create"], l.aufrufe
    assert_equal "Zwischentabellen: SGM 2027 St. Gallen 1", l.gepusht
    assert_match AENDERUNG, l.pr
  end

  def test_geaendert_bearbeitet_den_offenen_pr_und_schliesst_das_issue
    l = lauf(geaendert: true, pr: true, issue: true)
    refute l.rot
    assert_equal ["pr edit", "issue close"], l.aufrufe
    refute_nil l.gepusht
  end

  def test_unveraendert_tut_nichts
    l = lauf
    refute l.rot
    assert_empty l.aufrufe
    assert_nil l.gepusht
  end

  def test_unveraendert_schliesst_den_offenen_pr_und_das_issue
    l = lauf(pr: true, issue: true)
    refute l.rot
    assert_equal ["pr close", "issue close"], l.aufrufe
  end

  def test_fehlende_saison_oeffnet_das_issue_und_den_pr
    l = lauf(status: 2, geaendert: true, fehler: [SAISON_FEHLT])
    assert l.rot
    assert_equal ["issue create", "pr create"], l.aufrufe
    assert_match SAISON_FEHLT, l.issue
    assert_match "siehe #12", l.pr
    refute_nil l.gepusht
  end

  def test_fehlende_saison_ohne_aenderung_bearbeitet_das_issue
    l = lauf(status: 2, fehler: [SAISON_FEHLT], issue: true)
    assert l.rot
    assert_equal ["issue edit"], l.aufrufe
    assert_nil l.gepusht
  end

  def test_fehler_pusht_nichts_und_markiert_den_offenen_pr
    l = lauf(status: 1, geaendert: true, fehler: ["SGM 2027 St. Gallen 2: FEHLER: HTTP 500"], pr: true)
    assert l.rot
    assert_equal ["issue create", "pr edit"], l.aufrufe
    assert_match "HTTP 500", l.issue
    assert_match(/letzte Lauf.*siehe #12/, l.pr)
    assert_nil l.gepusht
  end

  def test_absturz_vor_dem_bericht_zeigt_das_log_im_issue
    l = lauf(status: 1, bericht: false)
    assert l.rot
    assert_equal ["issue create"], l.aufrufe
    assert_match "Absturz", l.issue
  end

  def test_roter_check_pusht_nichts_und_markiert_den_offenen_pr
    l = lauf(geaendert: true, check: false, pr: true)
    assert l.rot
    assert_equal ["issue create", "pr edit"], l.aufrufe
    assert_match "check-ausgabe", l.issue
    assert_nil l.gepusht
  end

  def test_gescheiterter_push_oeffnet_das_issue
    l = lauf(geaendert: true, scheitert: "push")
    assert l.rot
    assert_equal ["issue create"], l.aufrufe
    assert_match "fehlt.git", l.issue
  end

  def test_gescheiterter_pr_laesst_das_issue_offen
    l = lauf(geaendert: true, scheitert: "pr create", issue: true)
    assert l.rot
    assert_equal ["pr create", "issue edit"], l.aufrufe
    assert_match "pr create verboten", l.issue
  end

  def test_fehlende_saison_und_gescheiterter_pr_teilen_ein_issue
    l = lauf(status: 2, geaendert: true, fehler: [SAISON_FEHLT], scheitert: "pr create")
    assert l.rot
    assert_equal ["issue create", "pr create", "issue edit"], l.aufrufe
    assert_match SAISON_FEHLT, l.issue
    assert_match "pr create verboten", l.issue
  end
end
