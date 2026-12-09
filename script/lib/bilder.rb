# frozen_string_literal: true

# Checks the images in assets/img: no GPS data in a JPEG's, PNG's or WebP's EXIF data, at most 1 MB.
#   ruby script/lib/bilder.rb   prints each offending image and exits 1, or exits 0 (script/check runs it)
# Phone photos carry GPS coordinates in their EXIF data, and unshrunk photos slow the site down;
# script/foto writes neither. test/bilder_test.rb tests it.
module Bilder
  # These PNGs predate the 1 MB limit.
  LEGACY = %w[
    assets/img/2021-11-09-vortrag-milan-carlsen-naka.png
    assets/img/2025-08-18-wil-swiss-city-open.png
    assets/img/turniere/2026-02-yasin-simultan-gegner.png
    assets/img/turniere/2026-02-yasin-simultan.png
    assets/img/turniere/rapidturnier/2026/01/wolfgang_gruppenphoto.png
    assets/img/turniere/rapidturnier/2026/03/siegerfoto.png
  ].freeze

  module_function

  # What is wrong with an image's metadata, or nil: GPS data in the EXIF data of a JPEG, PNG or WebP.
  def metadata_problem(data)
    tiff = if data.start_with?("\xFF\xD8".b) then jpeg_exif(data)
           elsif data.start_with?("\x89PNG\r\n\x1A\n".b) then chunk(data, 8, "eXIf", "N", 12)
           elsif data[0, 4] == "RIFF" && data[8, 4] == "WEBP" then chunk(data, 12, "EXIF", "V", 8)
           end
    tiff += 6 if tiff && data[tiff, 6] == "Exif\0\0".b # some WebP writers keep the JPEG prefix
    "carries GPS data" if tiff && gps?(data, tiff)
  rescue NoMethodError, TypeError # a slice ran past the end of the data
    "has unreadable metadata"
  end

  # Offset of the TIFF header in the JPEG's EXIF segment, or nil.
  def jpeg_exif(data)
    i = 2
    while i + 4 <= data.size && data.getbyte(i) == 0xFF
      marker = data.getbyte(i + 1)
      return nil if marker == 0xDA # start of scan: no more metadata
      return i + 10 if marker == 0xE1 && data[i + 4, 6] == "Exif\0\0".b
      i += 2 + data[i + 2, 2].unpack1("n")
    end
    nil
  end

  # Offset of a chunk's data in a chunked file (PNG: length then type, WebP: type then length), or nil.
  # overhead: the bytes around a chunk's data (PNG 12: length, type, CRC; WebP 8: type, length).
  def chunk(data, i, type, len_format, overhead)
    png = len_format == "N"
    while i + 8 <= data.size
      return i + 8 if data[png ? i + 4 : i, 4] == type
      len = data[png ? i : i + 4, 4].unpack1(len_format)
      i += overhead + len + (png ? 0 : len % 2) # WebP pads odd chunks to even length
    end
    nil
  end

  # True if the EXIF IFD0 starting at TIFF header offset t points to a GPS IFD (tag 0x8825).
  def gps?(data, t)
    short, long = data[t, 2] == "II" ? %w[v V] : %w[n N]
    ifd = t + data[t + 4, 4].unpack1(long)
    (0...data[ifd, 2].unpack1(short)).any? { |k| data[ifd + 2 + 12 * k, 2].unpack1(short) == 0x8825 }
  end

  IMAGE = %w[.jpg .jpeg .png .webp .gif .tif .tiff .heic .avif].freeze

  # One line per offending image under dir, paths as given relative to the working directory.
  def problems(dir = "assets/img")
    Dir["#{dir}/**/*"].select { |f| IMAGE.include?(File.extname(f).downcase) }.sort.filter_map do |f|
      data = File.binread(f)
      if (problem = metadata_problem(data)) then "#{f}: #{problem}"
      elsif data.size > 1_000_000 && !LEGACY.include?(f) then "#{f}: #{data.size / 1000} KB, over 1 MB"
      end
    end
  end
end

if $PROGRAM_NAME == __FILE__
  bad = Bilder.problems
  abort "#{bad.join("\n")}\nscript/check: run these photos through script/foto" if bad.any?
end
