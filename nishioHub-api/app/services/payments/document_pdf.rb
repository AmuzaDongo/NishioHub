# A local PDF renderer: no remote HTML, scripts, fonts or image URLs are fetched.
module Payments::DocumentPdf
  def self.render(document)
    Renderer.new(Payments::DocumentDetails.call(document), logo: Payments::DocumentLogo.call).render
  end

  class Renderer
    PURPLE = [0.39, 0.04, 0.78].freeze
    INK = [0.06, 0.04, 0.19].freeze
    LIGHT = [0.96, 0.94, 0.99].freeze
    WHITE = [1, 1, 1].freeze
    def initialize(data, logo: nil)
      @logo = logo
      @data = data
      @commands = []
    end

    def rect(x, top, width, height, color)
      @commands << "#{color.join(' ')} rg #{x} #{842-top-height} #{width} #{height} re f"
    end

    def line(top)
      @commands << "0.74 0.66 0.88 RG 0.6 w 28 #{842-top} m 567 #{842-top} l S"
    end

    def text(value, x, top, size: 11, bold: false, color: INK, width: 530, limit: 10)
      # PDF standard fonts support Windows-1252. Replace unsupported glyphs safely.
      words = value.to_s.gsub(/[\r\n]+/, ' ').split
      rows = ['']
      capacity = [((width / (size * 0.55)).floor), 1].max
      words.each do |word|
        word.scan(/.{1,#{capacity}}/m).each do |part|
          if rows.last.length + part.length + 1 > capacity && rows.last.present?
            rows << part
          else
            rows[-1] = [rows.last.presence, part].compact.join(' ')
          end
        end
      end
      rows = rows.first(limit)
      rows.each_with_index do |row, index|
        encoded = row.encode('Windows-1252', invalid: :replace, undef: :replace, replace: '?').b
        escaped = encoded.gsub(/[\\()]/n) { |char| '\\'.b + char }
        @commands << "#{color.join(' ')} rg BT /#{bold ? 'F2' : 'F1'} #{size} Tf 1 0 0 1 #{x} #{842-top-size-index*(size+3)} Tm (".b + escaped + ') Tj ET'.b
      end
    end

    def amount(value)
      number = Payments::Money.major(value, @data[:currency])
      whole, fraction = number.split('.')
      whole = whole.reverse.scan(/.{1,3}/).join(',').reverse
      "#{@data[:currency]} #{whole}#{@data[:currency] == 'UGX' ? '' : '.' + fraction.to_s.ljust(2,'0')}"
    end

    def date(value)
      value.present? ? Time.iso8601(value).in_time_zone(SystemSetting.config['timezone']).strftime('%b %d, %Y') : 'Not specified'
    end

    def render
      data = @data
      issuer = data[:issuer]
      customer = data[:customer]
      heading = data[:kind].tr('_', ' ').upcase
      rect(0, 0, 595, 9, PURPLE)
      if @logo
        scale = [260.0 / @logo[:width], 80.0 / @logo[:height]].min
        width = @logo[:width] * scale
        height = @logo[:height] * scale
        @commands << "q #{width} 0 0 #{height} 30 #{842-30-height} cm /Logo Do Q"
      else
        text(issuer['platform_name'], 30, 30, size: 27, bold: true, color: PURPLE, width: 300, limit: 2)
        text(issuer['tagline'], 31, 95, size: 10)
      end
      text(heading, 355, 35, size: 27, bold: true, width: 210, limit: 1)
      rect(315, 86, 252, 40, PURPLE)
      text(data[:reference], 326, 95, size: 10, bold: true, color: WHITE, width: 230, limit: 2)
      text(issuer['name'], 30, 141, size: 16, bold: true, width: 290, limit: 2)
      [issuer['address'], issuer['email'], issuer['phone'].presence, issuer['website']].compact.each_with_index { |value,index| text(value,30,181+index*16,size:10,width:280,limit:1) }
      text("Issue Date: #{date(data[:issued_at])}", 350, 145, width: 215)
      text("Due Date: #{date(data[:due_at])}", 350, 168, width: 215) if data[:kind] == 'invoice'
      text("Reference: #{data[:order_reference]}",350,190,size:9,width:215,limit:2)
      text("Status: #{data[:status]}", 350, 226, bold: true, color: PURPLE, width: 215)
      line(252)
      rect(28, 268, 260, 119, LIGHT)
      rect(303, 268, 264, 119, LIGHT)
      text('Bill To', 40, 280, bold: true, color: PURPLE)
      text(customer[:name], 40, 302, size: 14, bold: true, width: 235, limit: 2)
      text([customer[:email], customer[:phone]].compact.join(' | '), 40, 343, size: 10, width: 235, limit: 2)
      text(data[:kind] == 'invoice' ? 'Invoice For' : 'Purchase', 315, 280, bold: true, color: PURPLE)
      text(data[:title], 315, 302, size: 13, bold: true, width: 240, limit: 3)
      text(data[:description], 315, 351, size: 9, width: 240, limit: 2)
      rect(28, 406, 539, 30, PURPLE)
      [['#',38],['Description',62],['Period',245],['Unit Price',350],['Qty',435],["Amount (#{data[:currency]})",474]].each { |label,x| text(label,x,414,size:10,bold:true,color:WHITE,width:110,limit:1) }
      rect(28, 436, 539, 91, LIGHT)
      item = data[:items].first
      text('1',38,449)
      text(item[:description],62,449,bold:true,width:173,limit:4)
      period = item[:months] ? "#{item[:months]} month(s)" : 'One purchase'
      period += " | #{date(item[:period_start])} - #{date(item[:period_end])}" if item[:period_start]
      text(period,245,449,size:9,width:97,limit:5)
      text(amount(item[:unit_price] || item[:amount]),350,449,size:9,width:78,limit:3)
      text(item[:quantity],438,449)
      text(amount(item[:amount]),474,449,size:9,bold:true,width:84,limit:3)
      text('Notes',30,550,size:14,bold:true,color:PURPLE)
      text("System-generated #{data[:kind].tr('_',' ')}. Order: #{data[:order_reference]}. For payment support, contact #{issuer['support_email']}. Payment and access are verified by the platform. This is not a certified tax invoice.",30,576,size:10,width:265,limit:8)
      [['Subtotal',data[:subtotal]],['Discount',-data[:discount]],['Funded contribution',-data[:funding]],['Tax',data[:tax]]].each_with_index do |(label,value),index|
        text(label,322,548+index*23,size:10,width:120)
        text(amount(value),455,548+index*23,size:10,width:110)
      end
      rect(312,644,255,33,PURPLE)
      text('Total',323,653,size:12,bold:true,color:WHITE,width:115)
      text(amount(data[:total]),433,653,size:12,bold:true,color:WHITE,width:125)
      rect(28,690,539,90,LIGHT)
      text('Your Invoice',40,706,size:15,bold:true,color:PURPLE,width:210)
      text('Scan the QR code or open the invoice to view current details in your account.',40,735,size:9,width:210,limit:2)
      qr = data[:qr]
      if qr
        draw_qr(qr, 297, 711, 62)
        text('Scan to view invoice',285,695,size:8,bold:true,width:100)
      end
      rect(388,710,165,30,PURPLE)
      text('View Invoice Online',400,718,size:11,bold:true,color:WHITE,width:150)
      text('Account sign-in is required.',388,746,size:8,width:165)
      line(790)
      text("#{issuer['email']} | #{issuer['support_email']} | #{issuer['website']}",30,799,size:8,width:535,limit:2)
      text("Thank you for being part of #{issuer['platform_name']}.",30,825,size:9,bold:true,color:PURPLE)
      build_pdf(data.dig(:qr,:url) || data[:checkout_url])
    end

    def draw_qr(qr, x, top, size)
      modules = qr[:modules]
      quiet = qr[:quiet_zone]
      unit = size.to_f / (modules.length + quiet * 2)
      rect(x, top, size, size, WHITE)
      modules.each_with_index do |row, y|
        row.each_with_index do |dark, column|
          rect(x + (column + quiet) * unit, top + (y + quiet) * unit, unit + 0.01, unit + 0.01, [0,0,0]) if dark
        end
      end
    end

    def build_pdf(url)
      commands = @commands.join("\n".b)
      # The link opens the authenticated invoice view and contains no access token.
      escaped_url = url.gsub(/[\\()]/) { |char| '\\' + char }
      objects = ['<< /Type /Catalog /Pages 2 0 R >>', '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R /F2 5 0 R >> >> /Contents 6 0 R /Annots [7 0 R] /XObject_PLACEHOLDER >>',
        '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
        '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
        "<< /Length #{commands.bytesize} >>\nstream\n".b + commands + "\nendstream".b,
        "<< /Type /Annot /Subtype /Link /Rect [388 102 553 132] /Border [0 0 0] /A << /S /URI /URI (#{escaped_url}) >> >>"]
      # The image is embedded in the file, so PDF viewers never need a network fetch.
      objects[2] = objects[2].sub('/XObject_PLACEHOLDER', '')
      if @logo
        objects[2] = objects[2].sub('/Resources <<', '/Resources << /XObject << /Logo 8 0 R >>')
        image = @logo[:data]
        objects << "<< /Type /XObject /Subtype /Image /Width #{@logo[:width]} /Height #{@logo[:height]} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length #{image.bytesize} >>\nstream\n".b + image + "\nendstream".b
      end
      pdf = "%PDF-1.4\n".b
      offsets = []
      objects.each_with_index do |object,index|
        offsets << pdf.bytesize
        pdf << "#{index+1} 0 obj\n".b << object.b << "\nendobj\n".b
      end
      start = pdf.bytesize
      pdf << "xref\n0 #{objects.length+1}\n0000000000 65535 f \n".b
      offsets.each { |offset| pdf << format('%010d 00000 n ',offset).b << "\n".b }
      pdf << "trailer\n<< /Size #{objects.length+1} /Root 1 0 R >>\nstartxref\n#{start}\n%%EOF\n".b
    end
  end
end
