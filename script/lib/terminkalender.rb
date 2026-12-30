# frozen_string_literal: true

# Checks that the Terminkalender (terminkalender/index.md) and the Jahreskalender
# (terminkalender/<jahr>/index.md) agree (GLOSSARY.md). A Termin is a table row under a month heading:
#   ## Januar 2027
#   | <nobr>Mo 04.01</nobr> | <nobr>19:45 Uhr</nobr> | Tschudiwies | Freier Spieleabend |
# The year comes from the heading, day and month from the row. Rows under any other heading are skipped,
# and so are sections of another year in a Jahreskalender. All columns are compared, markup such as the
# red span included; only whitespace may differ. A problem is:
#   - a Termin that differs between the two pages, or is on only one of them
#   - a month in which the Terminkalender lacks Termine because it ends before the Jahreskalender does
#   - a year of the Terminkalender without a Jahreskalender, or a Terminkalender without any Termin
#   - a row without a date like "04.01", which could not be compared
# Termine of a Jahreskalender before the first one of the Terminkalender are past and not checked.
# Today's date plays no part, so the result only changes with the pages.
#   ruby script/lib/terminkalender.rb   prints each problem and exits 1, or exits 0 (script/check runs it)
# test/terminkalender_test.rb tests it.
module Terminkalender
  SEITE = "terminkalender/index.md"
  MONATE = %w[Januar Februar März April Mai Juni Juli August September Oktober November Dezember].freeze

  # datum is [year, month, day], text the row's columns with whitespace collapsed, markup included.
  Termin = Struct.new(:datum, :text)

  module_function

  # One line per problem, paths relative to root.
  def problems(root = ".")
    haupt = termine(root, SEITE)
    return ["#{SEITE}: keine Termine gefunden («## <Monat> <Jahr>» mit Tabelle)"] if haupt.empty?

    erster, letzter = haupt.map(&:datum).minmax
    jahre = Dir.glob("terminkalender/[0-9]*/index.md", base: root).map { |f| f.split("/")[1].to_i }
    ohne_datum(root, SEITE) + (haupt.map { |t| t.datum[0] } | jahre.select { |j| j >= erster[0] }).sort.flat_map do |jahr|
      seite = "terminkalender/#{jahr}/index.md"
      next ["#{seite}: fehlt, der Terminkalender enthält Termine von #{jahr}"] unless jahre.include?(jahr)

      hier = haupt.select { |t| t.datum[0] == jahr }.group_by(&:datum)
      dort = termine(root, seite, jahr).select { |t| (t.datum <=> erster) >= 0 }.group_by(&:datum)
      spaeter, bis_letzter = (hier.keys | dort.keys).sort.partition { |datum| (datum <=> letzter).positive? }
      bis_letzter.flat_map { |datum| vergleich(seite, datum, hier.fetch(datum, []), dort.fetch(datum, [])) } +
        zu_kurz(seite, letzter, spaeter) + ohne_datum(root, seite, jahr)
    end
  end

  # One problem per month of the dates after the last Termin of the Terminkalender.
  def zu_kurz(seite, letzter, daten)
    daten.group_by { |jahr, monat,| "#{MONATE[monat - 1]} #{jahr}" }.map do |monat, tage|
      "#{SEITE}: endet am #{tag(letzter)}, im #{monat} fehlen Termine ab #{tag(tage.first)} (#{seite})"
    end
  end

  # The Termine of one date that differ. What is left after removing the equal ones is paired in page order.
  def vergleich(seite, datum, hier, dort)
    hier, dort = ohne(hier, dort), ohne(dort, hier)
    Array.new([hier.size, dort.size].max) do |i|
      fassung_hier = "Terminkalender «#{hier[i].text}»" if hier[i]
      fassung_dort = "Jahreskalender «#{dort[i].text}»" if dort[i]
      next "#{seite}: #{tag(datum)}: #{fassung_hier}, #{fassung_dort}" if fassung_hier && fassung_dort

      "#{fassung_hier ? seite : SEITE}: #{tag(datum)}: fehlt, #{fassung_hier || fassung_dort}"
    end
  end

  # liste without the elements of andere, each removed as often as it occurs there.
  def ohne(liste, andere)
    andere.each_with_object(liste.dup) { |t, rest| (i = rest.index(t)) && rest.delete_at(i) }
  end

  def tag(datum) = format("%02d.%02d.%d", *datum.reverse)

  # The Termine of a page, in page order; with nur_jahr only those of that year.
  def termine(root, seite, nur_jahr = nil) = zeilen(root, seite, nur_jahr).select(&:datum)

  def ohne_datum(root, seite, nur_jahr = nil)
    zeilen(root, seite, nur_jahr).reject(&:datum).map { |t| "#{seite}: kein Datum wie «Mo 04.01» in «#{t.text}»" }
  end

  # Every table row under a month heading but the table heads, as a Termin; datum is nil without a readable date.
  def zeilen(root, seite, nur_jahr)
    jahr = nil
    File.readlines(File.join(root, seite), encoding: "UTF-8", chomp: true).filter_map do |zeile|
      if zeile.start_with?("#")
        jahr = zeile[/\A#+\s+(?:#{MONATE.join("|")})\s+(\d{4})\b/, 1]&.to_i
        next
      end
      next unless jahr && jahr == (nur_jahr || jahr) && zeile.start_with?("|")
      next if zeile.match?(/\A\|\s*(?:Datum\s*\||:?-+:?\s*\|[\s|:-]*\z)/)

      spalten = zeile.strip.delete_prefix("|").delete_suffix("|").split("|").map { |s| s.split.join(" ") }
      treffer = spalten.first.to_s.match(/\b(\d{1,2})\.(\d{1,2})\b/)
      Termin.new(treffer && [jahr, treffer[2].to_i, treffer[1].to_i], spalten.join(" | "))
    end
  end
end

if $PROGRAM_NAME == __FILE__
  bad = Terminkalender.problems
  abort "#{bad.join("\n")}\nscript/check: change a Termin on both the Terminkalender and the Jahreskalender (see the header of script/lib/terminkalender.rb)" if bad.any?
end
