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
    (haupt.map { |t| t.datum[0] } | jahre.select { |j| j >= erster[0] }).sort.flat_map do |jahr|
      seite = "terminkalender/#{jahr}/index.md"
      next ["#{seite}: fehlt, der Terminkalender enthält Termine von #{jahr}"] unless jahre.include?(jahr)

      hier = haupt.select { |t| t.datum[0] == jahr }.group_by(&:datum)
      dort = termine(root, seite).select { |t| t.datum[0] == jahr && (t.datum <=> erster) >= 0 }.group_by(&:datum)
      spaeter, bis_letzter = (hier.keys | dort.keys).sort.partition { |datum| (datum <=> letzter).positive? }
      bis_letzter.flat_map { |datum| vergleich(seite, datum, hier.fetch(datum, []), dort.fetch(datum, [])) } +
        zu_kurz(seite, letzter, spaeter)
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
      haupt = "Terminkalender «#{hier[i].text}»" if hier[i]
      jahr = "Jahreskalender «#{dort[i].text}»" if dort[i]
      next "#{seite}: #{tag(datum)}: #{haupt}, #{jahr}" if haupt && jahr

      "#{haupt ? seite : SEITE}: #{tag(datum)}: fehlt, #{haupt || jahr}"
    end
  end

  # liste without the elements of andere, each removed as often as it occurs there.
  def ohne(liste, andere)
    andere.each_with_object(liste.dup) { |t, rest| (i = rest.index(t)) && rest.delete_at(i) }
  end

  def tag(datum) = format("%02d.%02d.%d", *datum.reverse)

  # The Termine of a page, in page order.
  def termine(root, seite)
    jahr = nil
    File.readlines(File.join(root, seite), encoding: "UTF-8", chomp: true).filter_map do |zeile|
      if zeile.start_with?("#")
        jahr = zeile[/\A#+\s+(?:#{MONATE.join("|")})\s+(\d{4})\b/, 1]&.to_i
        next
      end
      next unless jahr && zeile.start_with?("|")

      spalten = zeile.strip.delete_prefix("|").delete_suffix("|").split("|").map { |s| s.split.join(" ") }
      tag, monat = spalten.first.to_s.match(/\b(\d{1,2})\.(\d{1,2})\b/)&.captures&.map(&:to_i)
      Termin.new([jahr, monat, tag], spalten.join(" | ")) if tag
    end
  end
end

if $PROGRAM_NAME == __FILE__
  bad = Terminkalender.problems
  abort "#{bad.join("\n")}\nscript/check: change a Termin on both the Terminkalender and the Jahreskalender (see the header of script/lib/terminkalender.rb)" if bad.any?
end
