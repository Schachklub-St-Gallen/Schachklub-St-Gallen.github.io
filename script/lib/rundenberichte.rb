# frozen_string_literal: true

# Checks the Rundenberichte in _includes/<smm|sgm>/<jahr>/sgN/*.md:
#   - each is included by its Mannschaft page <smm|sgm>/<jahr>/sgN/index.md;
#   - in each match (a "### Heim - Gast (a - b)" heading with a table of Bretter), the Bretter add up
#     to the result in the heading, and the table's head cell ("a-b", as 2½-3½ or 2.5-3.5) says the same.
#     A Brett's result is 1-0, 0-1, ½-½ or 0-0, optionally followed by a note ("1-0 FF"). Only the
#     first table below a heading holds the Bretter; a later one (in the Teamcaptain's text) is skipped.
#     Every Brett names both players; an absent one is written FF (a Forfait), never left empty.
#     Headings without a table (a spielfrei Runde) are skipped; Bretter above the first heading are a problem.
#   - the date of each Runde on the Mannschaft pages ("## <runde>. Runde - <TT. Monat JJJJ>") against
#     the Spielplan in _data/tabellen/<smm|sgm>/<jahr>/sgN.yml (runden, written by script/tabellen): a Runde on one
#     day (von = bis) is played that day; a Runde in a week (the lower SMM leagues) on its Saturday.
#     A match played on another day is listed in AUSNAHMEN with its date. A Runde without data there is skipped.
#   ruby script/lib/rundenberichte.rb   prints each problem and exits 1, or exits 0 (script/check runs it)
# test/rundenberichte_test.rb tests it.
require "date"
require "yaml"

module Rundenberichte
  module_function

  MONATE = %w[Januar Februar März April Mai Juni Juli August September Oktober November Dezember].freeze
  RUNDE_DATUM = /^## (\d+)\. Runde - (.+?)\s*$/

  # Matches played on another day than the Spielplan's, [Mannschaft page, Runde] => date, each with its reason.
  AUSNAHMEN = {
    ["sgm/2024/sg1/index.md", 1] => Date.new(2023, 11, 18), # Nachholspiel gegen Triesen 1
    ["smm/2024/sg2/index.md", 7] => Date.new(2024, 8, 31) # vorgezogen, Spielplan: Woche vom 9. September
  }.freeze

  def datum_zeigen(datum) = "#{datum.day}. #{MONATE[datum.month - 1]} #{datum.year}"

  # "06. Juni 2026" or "6. Juni 2026" as a Date; nil if unreadable.
  def datum_lesen(text)
    m = text.match(/\A(\d{1,2})\. (\S+) (\d{4})\z/) or return nil
    monat = MONATE.index(m[2]) or return nil
    Date.new(m[3].to_i, monat + 1, m[1].to_i)
  rescue Date::Error
    nil
  end

  # The day a Runde is played on: von if it is one day, otherwise the Saturday of its week.
  def spieltag(von, bis)
    von == bis ? von : (von..bis).find(&:saturday?)
  end

  # Problems of the Runde dates on the Mannschaft pages, one line each, paths relative to root.
  def datum_probleme(root = ".", ausnahmen = AUSNAHMEN)
    Dir.chdir(root) do
      Dir["{smm,sgm}/*/sg*/index.md"].sort.flat_map do |seite|
        tabelle = "_data/tabellen/#{seite.delete_suffix('/index.md')}.yml"
        next [] unless File.exist?(tabelle)

        runden = (YAML.safe_load(File.read(tabelle), permitted_classes: [Date])["runden"] || [])
                 .to_h { |r| [r["runde"], spieltag(r["von"], r["bis"])] }
        File.read(seite).scan(RUNDE_DATUM).filter_map do |nummer, text|
          ueberschrift = "«## #{nummer}. Runde - #{text}»"
          datum = datum_lesen(text) or next "#{seite}: #{ueberschrift}: Datum unlesbar (TT. Monat JJJJ)"
          soll = ausnahmen.fetch([seite, nummer.to_i]) { runden[nummer.to_i] } or next
          "#{seite}: #{ueberschrift}: laut swisschess der #{datum_zeigen(soll)} (#{tabelle})" unless datum == soll
        end
      end
    end
  end

  # "1½", "½", "2.5", "4" as a number; nil if it is none of these.
  def zahl(text)
    m = text.strip.match(/\A(\d*)(½|\.5)?\z/) or return nil
    return nil if m[1].empty? && m[2].nil?
    m[1].to_i + (m[2] ? 0.5 : 0)
  end

  # "a-b" or "a - b" as [a, b]; nil if unreadable.
  def paar(text)
    teile = text.split("-", -1)
    return nil unless teile.size == 2
    werte = teile.map { |t| zahl(t) }
    werte.all? ? werte : nil
  end

  def zeigen(paar)
    paar.map { |x| x == x.to_i ? x.to_i.to_s : x.to_s }.join("-")
  end

  BRETT = /\A\|\s*\d+\s*\|/
  ERLAUBT = [[1, 0], [0, 1], [0.5, 0.5], [0, 0]].freeze

  # The lines of the first Markdown table in text.
  def erste_tabelle(text)
    zeilen = text.lines
    start = zeilen.index { |l| l.start_with?("|") } or return []
    zeilen[start..].take_while { |l| l.start_with?("|") }
  end

  # Problems of one Rundenbericht's matches, each without the file name.
  def resultat_probleme(text)
    vorspann, *abschnitte = text.split(/^### /, -1)
    vorspann_probleme = if vorspann.lines.any? { |l| l.match?(BRETT) }
                          ["Brettresultate ohne Überschrift «### Heim - Gast (a - b)»"]
                        else
                          []
                        end
    vorspann_probleme + abschnitte.flat_map do |abschnitt|
      titel = abschnitt.lines.first.strip
      tabelle = erste_tabelle(abschnitt)
      zeilen = tabelle.select { |l| l.match?(BRETT) }
      next [] if zeilen.empty?

      m = titel.match(/\((\d+(?:\.5)?) - (\d+(?:\.5)?)\)\s*\z/)
      next ["«#{titel}»: kein Resultat «(a - b)» am Ende der Überschrift"] unless m
      resultat = [m[1].to_f, m[2].to_f]

      summe = [0.0, 0.0]
      fehler = []
      zeilen.each do |zeile|
        zellen = zeile.split("|").map(&:strip)
        if zellen[2].to_s.empty? || zellen[3].to_s.empty?
          fehler << "«#{titel}», Brett #{zellen[1]}: Spieler fehlt (bei einem Forfait «FF» eintragen)"
        end
        brett = paar(zellen[4].to_s.split.first.to_s)
        if brett.nil? || !ERLAUBT.include?(brett)
          fehler << "«#{titel}», Brett #{zellen[1]}: Resultat «#{zellen[4]}» unlesbar"
        else
          summe = [summe[0] + brett[0], summe[1] + brett[1]]
        end
      end
      next fehler if fehler.any?

      if summe != resultat
        fehler << "«#{titel}»: die Bretter ergeben #{zeigen(summe)}, nicht #{zeigen(resultat)}"
      end
      kopf = tabelle.find { |l| l.match?(/\A\|\s*Brett\s*\|/) }
      kopfzelle = kopf&.split("|")&.map(&:strip)&.[](4)
      if kopfzelle && paar(kopfzelle) != resultat
        fehler << "«#{titel}»: der Tabellenkopf sagt «#{kopfzelle}», nicht #{zeigen(resultat)}"
      end
      fehler
    end
  end

  # One line per problem, paths relative to root.
  def problems(root = ".")
    Dir.chdir(root) do
      Dir["_includes/{smm,sgm}/*/sg*/*.md"].sort.flat_map do |datei|
        seite = "#{File.dirname(datei).delete_prefix('_includes/')}/index.md"
        include_pfad = datei.delete_prefix("_includes/")
        probleme = resultat_probleme(File.read(datei)).map { |p| "#{datei}: #{p}" }
        eingebunden = /\{%-?\s*include\s+#{Regexp.escape(include_pfad)}\s*-?%\}/
        unless File.exist?(seite) && File.read(seite).match?(eingebunden)
          probleme.unshift("#{datei}: nicht eingebunden in #{seite}")
        end
        probleme
      end
    end
  end
end

if $PROGRAM_NAME == __FILE__
  bad = Rundenberichte.problems + Rundenberichte.datum_probleme
  abort "#{bad.join("\n")}\nscript/check: correct these Rundenberichte (see the header of script/lib/rundenberichte.rb)" if bad.any?
end
