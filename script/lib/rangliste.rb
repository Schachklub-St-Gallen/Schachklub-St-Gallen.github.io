# frozen_string_literal: true

# Turns a Swiss-Manager Rangliste export (HTML, "Tabelle nach Wertung" or a plain Rangliste) into the
# club's table include, the markup of _includes/turniere/rapidturnier/2026/03/schlussrangliste.html:
# a results-table div, class s1, header row g1b, then rows g1/g2 in turn. The FED column and the
# export's widths and styles are dropped; every other cell keeps its text, entities included.
# From 9 rounds up the div also gets class compact (narrower cells), so the table fits a 1280 px window.
#
# With round columns (a header cell with colspan="3": opponent, colour, result), it also checks
#   - each row's round results add up to its points (the Pkte or Pkt. column);
#   - each game is in both players' rows: the opponent column holds the opponent's RANK (Rg.), not
#     the Startnummer, and the opponent's row names this player's rank, the other colour (w/s) and
#     the complementary result. A "-" opponent is a spielfrei or absent round and is not checked.
# Results are 1, 0, ½ (or &frac12;), and + / - for a game won or lost by Forfait.
#
# Rangliste.umwandeln(html) returns [include, problems]; problems is empty when every check passes.
# script/rangliste is the command; test/rangliste_test.rb tests it.
module Rangliste
  module_function

  Zelle = Struct.new(:text, :align, :colspan)

  # A Rangliste with this many rounds or more gets class compact (custom-styles.css).
  KOMPAKT_AB_RUNDEN = 9

  def zellen(tr)
    tr.scan(%r{<td([^>]*)>(.*?)</td>}mi).map do |attrs, inhalt|
      Zelle.new(inhalt.gsub(%r{</?b>}i, "").strip,
                attrs[/align\s*=\s*"?(\w+)/i, 1],
                attrs[/colspan\s*=\s*"?(\d+)/i, 1]&.to_i)
    end
  end

  def zeilen(html)
    html.scan(%r{<tr[^>]*>(.*?)</tr>}mi).map { |(tr)| zellen(tr) }.reject(&:empty?)
  end

  # "1", "0", "½", "&frac12;", "2&frac12;", "3.5", "+", "-" as a number; nil if none of these.
  def wert(text)
    t = text.gsub("&frac12;", "½").strip
    return 1.0 if t == "+"
    return 0.0 if t == "-"
    m = t.match(/\A(\d*)(½|\.5)?\z/) or return nil
    return nil if m[1].empty? && m[2].nil?
    m[1].to_i + (m[2] ? 0.5 : 0)
  end

  def td(zelle, kopf: false)
    attrs = +""
    attrs << %( colspan="#{zelle.colspan}") if zelle.colspan
    attrs << %( align="#{zelle.align}") if zelle.align
    text = kopf ? "<b>#{zelle.text}</b>" : zelle.text
    "            <td#{attrs}>#{text}</td>"
  end

  def umwandeln(html)
    kopf, *daten = zeilen(html)
    raise ArgumentError, "keine Tabelle gefunden" if kopf.nil? || daten.empty?

    # Column index of each header cell in the data rows, where a round spans three cells.
    spalten = []
    kopf.each { |z| spalten << [z, spalten.empty? ? 0 : spalten.last[1] + (spalten.last[0].colspan || 1)] }
    index = ->(name) { spalten.find { |z, _| z.text == name }&.last }
    fed = index.call("FED")
    breite = spalten.last[1] + (spalten.last[0].colspan || 1)
    daten.each_with_index do |zeile, i|
      raise ArgumentError, "Zeile #{i + 1}: #{zeile.size} Zellen, Kopf hat #{breite}" unless zeile.size == breite
    end

    probleme = pruefen(spalten, daten, index)

    behalten = ->(zeile) { zeile.each_with_index.reject { |_, i| i == fed }.map(&:first) }
    aus = []
    compact = kopf.count { |z| z.colspan == 3 } >= KOMPAKT_AB_RUNDEN ? " compact" : ""
    aus << %(<div class="results-table centered-table-large#{compact}">)
    aus << '    <TABLE class="s1" BORDER="0" CELLPADDING="1" CELLSPACING="1">'
    aus << "        <TR class=g1b>"
    aus.concat(kopf.reject { |z| z.text == "FED" }.map { |z| td(z, kopf: true) })
    aus << "        </tr>"
    daten.each_with_index do |zeile, i|
      aus << "        <TR class=#{i.even? ? 'g1' : 'g2'}>"
      aus.concat(behalten.call(zeile).map { |z| td(z) })
      aus << "        </tr>"
    end
    aus << "    </TABLE>"
    aus << "</div>"
    [aus.join("\n") + "\n", probleme]
  end

  def pruefen(spalten, daten, index)
    runden = spalten.select { |z, _| z.colspan == 3 }.map(&:last)
    return [] if runden.empty?

    rg = index.call("Rg.")
    name = index.call("Name")
    punkte = index.call("Pkte") || index.call("Pkt.")
    probleme = []
    nach_rang = daten.to_h { |z| [z[rg].text, z] }

    daten.each do |z|
      wer = "#{z[name].text} (Rg. #{z[rg].text})"
      summe = runden.sum { |r| wert(z[r + 2].text) || 0 }
      if punkte && wert(z[punkte].text) != summe
        probleme << "#{wer}: Runden ergeben #{summe}, Punkte-Spalte sagt #{z[punkte].text}"
      end
      runden.each_with_index do |r, k|
        gegner, farbe, res = z[r, 3].map(&:text)
        next if gegner == "-"

        andere = nach_rang[gegner]
        unless andere
          probleme << "#{wer}, #{k + 1}. Runde: kein Rang #{gegner} in der Tabelle"
          next
        end
        g2, f2, r2 = andere[r, 3].map(&:text)
        erwartet_farbe = { "w" => "s", "s" => "w" }[farbe]
        ok = g2 == z[rg].text && f2 == erwartet_farbe && wert(res) && wert(r2) && wert(res) + wert(r2) == 1
        probleme << "#{wer}, #{k + 1}. Runde: Gegner Rg. #{gegner} hat #{g2} #{f2} #{r2} (Gegner-Spalte ist der Rang, nicht die SNr)" unless ok
      end
    end
    probleme
  end
end
