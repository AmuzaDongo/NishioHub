require 'chunky_png'
require 'open3'
require 'zlib'

module Payments::DocumentLogo
  DEFAULT_PATH = Rails.root.join('app/assets/images/invoice-logo.png')

  def self.call
    attachment = SystemSetting.current.logo
    png = if attachment.attached?
      attachment.blob.open do |file|
        if attachment.blob.content_type == 'image/png'
          File.binread(file.path)
        else
          # Only a locally stored, validated raster upload is passed to the decoder.
          result, _error, status = Open3.capture3('convert', '-limit', 'memory', '32MiB', '-limit', 'map', '64MiB',
            '-limit', 'disk', '64MiB', '-limit', 'time', '10', "#{file.path}[0]", '-auto-orient',
            '-resize', '1200x400>', '-background', 'white', '-alpha', 'remove', 'PNG32:-', binmode: true)
          raise IOError, 'Unable to decode uploaded logo' unless status.success?
          result
        end
      end
    else
      File.binread(DEFAULT_PATH)
    end
    decode(png)
  rescue ChunkyPNG::Exception, IOError, Errno::ENOENT, ActiveStorage::FileNotFoundError => error
    Rails.logger.warn("Invoice logo fallback: #{error.class}")
    decode(File.binread(DEFAULT_PATH))
  end

  def self.decode(png)
    png = png.b
    # Check dimensions before allocating pixels for compressed PNG uploads.
    raise IOError, 'Invalid logo image' unless png.start_with?("\x89PNG\r\n\x1a\n".b) && png.bytesize >= 24
    width, height = png.byteslice(16, 8).unpack('NN')
    raise IOError, 'Logo dimensions exceed print limits' unless width.positive? && height.positive? && width * height <= 4_000_000
    image = ChunkyPNG::Image.from_blob(png)
    if width > 1200 || height > 400
      ratio = [1200.0 / width, 400.0 / height].min
      image = image.resample_nearest_neighbor([(width * ratio).round, 1].max, [(height * ratio).round, 1].max)
    end
    rgb = image.pixels.flat_map do |pixel|
      alpha = ChunkyPNG::Color.a(pixel)
      [ChunkyPNG::Color.r(pixel), ChunkyPNG::Color.g(pixel), ChunkyPNG::Color.b(pixel)].map { |value| (value * alpha + 255 * (255-alpha) + 127) / 255 }
    end.pack('C*')
    {width: image.width, height: image.height, data: Zlib::Deflate.deflate(rgb)}
  end
end
