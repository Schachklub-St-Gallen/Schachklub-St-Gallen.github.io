# frozen_string_literal: true

# Checks that the menu and the info page link the aktuelle Saison (GLOSSARY.md) of the SMM and the SGM,
# the newest one with a Rundenbericht (_includes/<smm|sgm>/<jahr>/sgN/bericht-r*.md, of any Mannschaft):
#   - the menu entry in _config.yml:              - SMM: "smm/<jahr>/sg1"
#   - every link to a Mannschaft page in info/index.md (the Teamcaptain lists), however it is written:
#     ../smm/<jahr>/sgN, /smm/<jahr>/sgN/, a full URL
# A missing menu entry or a list without links is a problem too. A competition without any Rundenbericht
# is skipped.
# Also checks that each list item in info/index.md that links a Mannschaft page names exactly the
# Teamcaptains of that page, in any order:
#   - in the list:   - [St. Gallen N](<link>): A und B
#   - on the page:   "… unter Teamcaptain A." or "… unter den Teamcaptains A und B."
# A link to a page that does not exist is left to script/check's link check.
#   ruby script/lib/aktuelle_saison.rb   prints each problem and exits 1, or exits 0 (script/check runs it)
# test/aktuelle_saison_test.rb tests it.
module AktuelleSaison
  module_function

  # The year of the aktuelle Saison; nil without any Rundenbericht.
  def jahr(wettbewerb, root = ".")
    Dir.glob("_includes/#{wettbewerb}/*/sg*/bericht-r*.md", base: root).map { |f| f.split("/")[2].to_i }.max
  end

  # The Teamcaptains in "A", "A und B" or "A, B und C", sorted.
  def namen(text) = text.split(/,|\bund\b/).map { |n| n.split.join(" ") }.reject(&:empty?).sort

  # One line per problem, paths relative to root.
  def problems(root = ".") = link_probleme(root) + namen_probleme(root)

  def namen_probleme(root)
    info = File.read(File.join(root, "info/index.md"))
    info.scan(/^- \[[^\]]*\]\([^)]*\b((?:smm|sgm)\/\d+\/sg\d+)\b[^)]*\):?(.*)$/).filter_map do |mannschaft, liste|
      seite = "#{mannschaft}/index.md"
      next unless File.exist?(File.join(root, seite))

      soll = namen(File.read(File.join(root, seite))[/\bunter\s+(?:den\s+)?Teamcaptains?\s+([^.]+)\./, 1].to_s)
      next "#{seite}: kein Teamcaptain gefunden («unter Teamcaptain A.»)" if soll.empty?

      ist = namen(liste)
      next if ist == soll

      "info/index.md: Teamcaptain #{mannschaft}: #{ist.empty? ? "kein Name" : ist.join(", ")}, auf der Mannschaftsseite #{soll.join(", ")}"
    end
  end

  def link_probleme(root)
    config = File.read(File.join(root, "_config.yml"))
    info = File.read(File.join(root, "info/index.md"))
    %w[smm sgm].flat_map do |wettbewerb|
      soll = jahr(wettbewerb, root) or next []
      name = wettbewerb.upcase
      { "_config.yml: Menüeintrag #{name}" => config.scan(/^\s*- #{name}: "#{wettbewerb}\/(\d+)\/sg1"\s*$/),
        "info/index.md: Teamcaptains #{name}" => info.scan(/\b#{wettbewerb}\/(\d+)\/sg\d+/) }.filter_map do |ort, treffer|
        jahre = treffer.flatten.map(&:to_i).uniq
        next if jahre == [soll]

        ist = jahre.empty? ? "kein Link gefunden" : "verlinkt #{jahre.sort.join(", ")}"
        "#{ort}: #{ist}, die aktuelle Saison ist #{soll}"
      end
    end
  end
end

if $PROGRAM_NAME == __FILE__
  bad = AktuelleSaison.problems
  abort "#{bad.join("\n")}\nscript/check: link the aktuelle Saison and name its Teamcaptains (see the header of script/lib/aktuelle_saison.rb)" if bad.any?
end
