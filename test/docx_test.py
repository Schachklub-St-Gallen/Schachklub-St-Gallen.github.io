"""Tests for .claude/skills/bericht-veroeffentlichen/docx-zu-markdown. The Word documents are built
here, with just the markup under test. Run: python3 -I test/docx_test.py (script/check runs it)."""
import sys

sys.dont_write_bytecode = True  # keep __pycache__ out of the skill folder

import importlib.machinery
import importlib.util
import os
import tempfile
import unittest
import zipfile

SCRIPT = os.path.join(os.path.dirname(__file__), "..", ".claude", "skills", "bericht-veroeffentlichen", "docx-zu-markdown")
loader = importlib.machinery.SourceFileLoader("docx_zu_markdown", SCRIPT)
spec = importlib.util.spec_from_loader(loader.name, loader)
docx = importlib.util.module_from_spec(spec)
loader.exec_module(docx)

NS = ('xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
      'xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006"')


def paragraphs(body, links=None):
    """docx.paragraphs of a document with this body XML and these relationship id -> URL links."""
    rels = "".join(f'<Relationship Id="{i}" Type="hyperlink" Target="{url}" TargetMode="External"/>'
                   for i, url in (links or {}).items())
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "bericht.docx")
        with zipfile.ZipFile(path, "w") as z:
            z.writestr("word/document.xml", f"<w:document {NS}><w:body>{body}</w:body></w:document>")
            z.writestr("word/_rels/document.xml.rels",
                       f'<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">{rels}</Relationships>')
        return docx.paragraphs(path)


def run(text):
    return f'<w:r><w:t xml:space="preserve">{text}</w:t></w:r>'


class DocxZuMarkdownTest(unittest.TestCase):
    def test_umbruch_bleibt_tab_wird_leerzeichen(self):
        body = "<w:p><w:r><w:t>Rangliste U10:</w:t><w:br/><w:t>Aleksandar</w:t><w:tab/><w:t>2. Platz</w:t></w:r></w:p>"
        self.assertEqual(paragraphs(body), ["Rangliste U10:  \nAleksandar 2. Platz"])

    def test_leere_absaetze_fallen_weg(self):
        self.assertEqual(paragraphs("<w:p/>" + "<w:p>" + run("Text") + "</w:p>" + "<w:p>" + run(" ") + "</w:p>"), ["Text"])

    def test_textfeld_erscheint_einmal_als_eigener_absatz(self):
        box = "<w:txbxContent><w:p>" + run("Bildtext") + "</w:p></w:txbxContent>"
        body = ("<w:p>" + run("Vor ") + "<w:r><mc:AlternateContent><mc:Choice><w:drawing>" + box +
                "</w:drawing></mc:Choice><mc:Fallback><w:pict>" + box + "</w:pict></mc:Fallback>"
                "</mc:AlternateContent></w:r>" + run("nach") + "</w:p>")
        self.assertEqual(paragraphs(body), ["Vor nach", "Bildtext"])

    def test_hyperlink_element(self):
        body = '<w:p><w:hyperlink r:id="rId1">' + run("U10") + "</w:hyperlink></w:p>"
        self.assertEqual(paragraphs(body, {"rId1": "https://chess-results.com/tnr1.aspx?lan=0&amp;art=1"}),
                         ["[U10](https://chess-results.com/tnr1.aspx?lan=0&art=1)"])

    def test_einfaches_feld(self):
        body = '<w:p><w:fldSimple w:instr=" HYPERLINK &quot;https://a.ch/&quot; ">' + run("Feld") + "</w:fldSimple></w:p>"
        self.assertEqual(paragraphs(body), ["[Feld](https://a.ch/)"])

    def test_komplexes_feld(self):
        body = ("<w:p>" + run("Siehe ") + '<w:r><w:fldChar w:fldCharType="begin"/></w:r>'
                '<w:r><w:instrText> HYPERLINK "https://b.ch/" </w:instrText></w:r>'
                '<w:r><w:fldChar w:fldCharType="separate"/></w:r>' + run("Rangliste") +
                '<w:r><w:fldChar w:fldCharType="end"/></w:r>' + run(".") + "</w:p>")
        self.assertEqual(paragraphs(body), ["Siehe [Rangliste](https://b.ch/)."])

    def test_klammern_im_link_werden_maskiert(self):
        body = '<w:p><w:hyperlink r:id="rId1">' + run("U10 [Endstand]") + "</w:hyperlink></w:p>"
        self.assertEqual(paragraphs(body, {"rId1": "https://a.ch/x(1)"}), [r"[U10 \[Endstand\]](<https://a.ch/x(1)>)"])

    def test_eingefuegter_text_zaehlt(self):
        self.assertEqual(paragraphs("<w:p><w:ins>" + run("neu") + "</w:ins></w:p>"), ["neu"])


if __name__ == "__main__":
    unittest.main()
