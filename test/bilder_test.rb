# frozen_string_literal: true

# Tests for script/lib/bilder.rb, the image check of script/check. The images are built here, byte
# by byte, with just the metadata under test. Run: ruby test/bilder_test.rb (script/check runs it).

require "minitest/autorun"
require "tmpdir"
require "zlib"
require_relative "../script/lib/bilder"

class BilderTest < Minitest::Test
  # A TIFF header (big-endian) whose IFD0 holds one entry with this tag.
  def tiff(tag)
    "MM\0*".b + [8, 1, tag, 4, 1, 26, 0].pack("NnnnNNN")
  end

  GPS = 0x8825
  KAMERA = 0x010F

  def jpeg(exif)
    "\xFF\xD8".b + [0xFFE1, exif.size + 8].pack("nn") + "Exif\0\0".b + exif + "\xFF\xDA\0\x02\xFF\xD9".b
  end

  def png(exif)
    chunk = ->(type, data) { [data.size].pack("N") + type + data + [Zlib.crc32(type + data)].pack("N") }
    "\x89PNG\r\n\x1A\n".b + chunk.("IHDR", [1, 1, 8, 2, 0, 0, 0].pack("NNCCCCC")) +
      chunk.("eXIf", exif) + chunk.("IEND", "")
  end

  def webp(exif)
    body = "WEBP".b + "VP8X" + [10].pack("V") + ("\0" * 10) + "EXIF" + [exif.size].pack("V") + exif
    body += "\0" if exif.size.odd?
    "RIFF".b + [body.size].pack("V") + body
  end

  def problems(files)
    Dir.mktmpdir do |dir|
      files.each { |name, data| File.binwrite(File.join(dir, name), data) }
      Bilder.problems(dir).map { |line| line.delete_prefix("#{dir}/") }
    end
  end

  def test_gps_in_jpeg_png_und_webp_faellt_auf
    assert_equal ["a.jpg: carries GPS data", "b.PNG: carries GPS data", "c.WEBP: carries GPS data",
                  "d.Jpg: carries GPS data"],
                 problems("a.jpg" => jpeg(tiff(GPS)), "b.PNG" => png(tiff(GPS)),
                          "c.WEBP" => webp("Exif\0\0".b + tiff(GPS)), "d.Jpg" => jpeg(tiff(GPS)))
  end

  def test_exif_ohne_gps_besteht
    assert_empty problems("a.jpg" => jpeg(tiff(KAMERA)), "b.png" => png(tiff(KAMERA)), "c.webp" => webp(tiff(KAMERA)))
  end

  def test_kaputte_metadaten_nennen_die_datei
    kaputt = "\xFF\xD8\xFF\xE1\x00\x10Exif\0\0II*\0\xFF\xFF\x00\x00".b
    assert_equal ["a.jpg: has unreadable metadata"], problems("a.jpg" => kaputt)
  end

  def test_grosse_datei_faellt_auf_andere_endungen_nicht
    assert_equal ["a.jpg: 1000 KB, over 1 MB"],
                 problems("a.jpg" => jpeg(tiff(KAMERA)) + ("\0" * 1_000_000), "notiz.txt" => "\0" * 2_000_000)
  end
end
