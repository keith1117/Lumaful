# Builds the files that upload scenarios attach, so no binary fixtures need to
# be committed. Files are written once per run to tmp/cucumber_uploads/.
#
# Active Storage identifies a file's type from its leading "magic" bytes, so the
# images only need a correct header to be treated as JPEG or PNG.
module GeneratedUploadFiles
  UPLOAD_DIR = Rails.root.join("tmp/cucumber_uploads")

  # A complete 1x1 transparent PNG.
  PNG_BYTES = [
    "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c4" \
    "890000000d49444154789c6360000002000154a24f5d0000000049454e44ae426082"
  ].pack("H*").freeze

  # JPEG start-of-image marker followed by a JFIF header.
  JPEG_HEADER = [ "ffd8ffe000104a46494600010100000100010000" ].pack("H*").freeze
  JPEG_END = [ "ffd9" ].pack("H*").freeze

  PDF_BYTES = "%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\ntrailer << /Root 1 0 R >>\n%%EOF\n".freeze

  SIX_MEGABYTES = 6 * 1024 * 1024

  CONTENTS = {
    "cover.png" => -> { PNG_BYTES },
    "cover.jpg" => -> { JPEG_HEADER + ("\x00".b * 1024) + JPEG_END },
    "flyer.pdf" => -> { PDF_BYTES },
    "huge_cover.jpg" => -> { JPEG_HEADER + ("\x00".b * SIX_MEGABYTES) + JPEG_END }
  }.freeze

  def generated_upload_path(name)
    builder = CONTENTS.fetch(name) do
      raise ArgumentError, "No generated upload named #{name.inspect}. " \
                           "Known files: #{CONTENTS.keys.join(', ')}"
    end

    path = UPLOAD_DIR.join(name)
    unless path.exist?
      FileUtils.mkdir_p(UPLOAD_DIR)
      File.binwrite(path, builder.call)
    end
    path.to_s
  end
end

World(GeneratedUploadFiles)
