require "base64"

# Builds the upload fixtures in tmp/cucumber_uploads/.
module GeneratedUploadFiles
  UPLOAD_DIR = Rails.root.join("tmp/cucumber_uploads")

  PNG_BYTES = Base64.strict_decode64(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNQTZgAAAHDARZbUKiYAAAA" \
    "AElFTkSuQmCC"
  ).freeze

  JPEG_BYTES = Base64.strict_decode64(
    "/9j/4AAQSkZJRgABAQAASABIAAD/4QBMRXhpZgAATU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6AB" \
    "AAMAAAABAAEAAKACAAQAAAABAAAAAaADAAQAAAABAAAAAQAAAAD/7QA4UGhvdG9zaG9wIDMuMAA4QklN" \
    "BAQAAAAAAAA4QklNBCUAAAAAABDUHYzZjwCyBOmACZjs+EJ+/8AAEQgAAQABAwEiAAIRAQMRAf/EAB8A" \
    "AAEFAQEBAQEBAAAAAAAAAAABAgMEBQYHCAkKC//EALUQAAIBAwMCBAMFBQQEAAABfQECAwAEEQUSITFB" \
    "BhNRYQcicRQygZGhCCNCscEVUtHwJDNicoIJChYXGBkaJSYnKCkqNDU2Nzg5OkNERUZHSElKU1RVVldY" \
    "WVpjZGVmZ2hpanN0dXZ3eHl6g4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfI" \
    "ycrS09TV1tfY2drh4uPk5ebn6Onq8fLz9PX29/j5+v/EAB8BAAMBAQEBAQEBAQEAAAAAAAABAgMEBQYH" \
    "CAkKC//EALURAAIBAgQEAwQHBQQEAAECdwABAgMRBAUhMQYSQVEHYXETIjKBCBRCkaGxwQkjM1LwFWJy" \
    "0QoWJDThJfEXGBkaJicoKSo1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoKDhIWG" \
    "h4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uLj5OXm5+jp6vLz" \
    "9PX29/j5+v/bAEMAAgICAgICAwICAwUDAwMFBgUFBQUGCAYGBgYGCAoICAgICAgKCgoKCgoKCgwMDAwM" \
    "DA4ODg4ODw8PDw8PDw8PD//bAEMBAgICBAQEBwQEBxALCQsQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQ" \
    "EBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEP/dAAQAAf/aAAwDAQACEQMRAD8A+T6KKK/og/ns/9k="
  ).freeze

  PDF_BYTES = "%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\ntrailer << /Root 1 0 R >>\n%%EOF\n".freeze

  # Insert valid JPEG comment segments after the first metadata segment.
  # This brings the file above 5 MB without corrupting its image data.
  JPEG_METADATA_END = 4 + JPEG_BYTES.byteslice(4, 2).unpack1("n")
  JPEG_COMMENT = "\xff\xfe".b + [ 65_535 ].pack("n") + (" " * 65_533).b

  CONTENTS = {
    "cover.png" => -> { PNG_BYTES },
    "cover.jpg" => -> { JPEG_BYTES },
    "flyer.pdf" => -> { PDF_BYTES },
    "huge_cover.jpg" => -> { JPEG_BYTES.dup.insert(JPEG_METADATA_END, JPEG_COMMENT * 96) }
  }.freeze

  def generated_upload_path(name)
    builder = CONTENTS.fetch(name) do
      raise ArgumentError, "No generated upload named #{name.inspect}. " \
                           "Known files: #{CONTENTS.keys.join(', ')}"
    end

    path = UPLOAD_DIR.join(name)
    FileUtils.mkdir_p(UPLOAD_DIR)
    File.binwrite(path, builder.call)
    path.to_s
  end
end

World(GeneratedUploadFiles)
