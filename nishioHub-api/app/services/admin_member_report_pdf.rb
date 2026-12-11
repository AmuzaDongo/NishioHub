require 'prawn'
require 'prawn/table'
require 'chunky_png'
require 'stringio'
class AdminMemberReportPdf
  PURPLE = '6D28D9'
  INK = '171136'
  MUTED = '64748B'
  def initialize(kind:, rows:, actor:, filters:, selected:)
    @kind, @rows, @actor, @filters, @selected = kind, rows, actor, filters, selected
    @config = SystemSetting.config
    @now = Time.current.in_time_zone(@config['timezone'])
    @title = "#{kind.capitalize} directory"
  end
  def render
    @pdf = Prawn::Document.new(page_size: 'A4', page_layout: :landscape, margin: [105, 32, 47, 32], info: { Title: "#{@config['platform_name']} — #{@title}", Author: @config['organization_name'].presence || @config['platform_name'], Subject: 'Administrative member report' })
    @pdf.font_families.update('Platform' => { normal: Rails.root.join('app/assets/fonts/DejaVuSans.ttf').to_s, bold: Rails.root.join('app/assets/fonts/DejaVuSans-Bold.ttf').to_s })
    @pdf.font('Platform')
    @pdf.font_size(9)
    logo = Payments::DocumentLogo.call
    @logo = StringIO.new(ChunkyPNG::Image.from_rgb_stream(logo[:width], logo[:height], Zlib::Inflate.inflate(logo[:data])).to_blob)
    @pdf.repeat(:all) { stationery }
    @pdf.fill_color(INK)
    @pdf.text(@selected ? 'Selected records' : 'Filtered report', size: 11, style: :bold)
    @pdf.move_down(5)
    @pdf.fill_color(MUTED)
    @pdf.text("Prepared by #{@actor.full_name} · #{@rows.size.to_fs(:delimited)} #{@kind}#{@rows.size == 1 ? '' : 's'}", size: 8)
    @pdf.move_down(8)
    @pdf.text(@filters.join('   |   '), size: 8, leading: 3)
    @pdf.move_down(12)
    summary
    @pdf.move_down(14)
    if @rows.empty?
      @pdf.fill_color(MUTED)
      @pdf.text("No #{@kind}s match these filters.", size: 12)
    else
      table
    end
    @pdf.number_pages('Page <page> of <total>', at: [@pdf.bounds.width - 145, -20], width: 145, align: :right, size: 8, color: MUTED)
    @pdf.render
  end
  private
  def stationery
    @pdf.canvas do
      width = @pdf.page.dimensions[2]
      height = @pdf.page.dimensions[3]
      @pdf.fill_color(PURPLE)
      @pdf.fill_rectangle([0, height], width, 7)
      @pdf.fill_color('F8F5FF')
      @pdf.fill_rectangle([0, height - 7], width, 82)
      @logo.rewind
      @pdf.image(@logo, at: [32, height - 22], fit: [180, 49])
      @pdf.fill_color(INK)
      @pdf.text_box(@title, at: [width - 340, height - 25], width: 308, size: 20, style: :bold, align: :right)
      @pdf.fill_color(MUTED)
      @pdf.text_box("#{@now.strftime('%d %b %Y, %H:%M')} · #{@config['timezone']}", at: [width - 340, height - 54], width: 308, size: 8, align: :right)
      @pdf.stroke_color('DDD6FE')
      @pdf.stroke_line([32, 38], [width - 32, 38])
      @pdf.text_box("#{@config['platform_name']} · #{@config['tagline']}", at: [32, 27], width: width - 210, size: 8, color: MUTED)
    end
  end
  def summary
    verified_key = @kind == 'mentor' ? :verified : :email_verified
    data = [["TOTAL #{@kind.upcase}S", 'ACTIVE', @kind == 'mentor' ? 'PROFILE VERIFIED' : 'EMAIL VERIFIED'], [@rows.size.to_fs(:delimited), @rows.count { |row| row[:status] == 'active' }.to_fs(:delimited), @rows.count { |row| row[verified_key] }.to_fs(:delimited)]]
    @pdf.table(data, width: @pdf.bounds.width, cell_style: { borders: [], background_color: 'F4EFFF', padding: [8, 12], text_color: PURPLE }) do |table|
      table.row(0).font_size = 7
      table.row(1).font_size = 17
      table.row(1).font_style = :bold
    end
  end
  def text(value) = ERB::Util.html_escape(value.to_s.presence || '—')
  def date(value)
    return '—' if value.blank?
    format = { 'iso' => '%Y-%m-%d', 'day_first' => '%d/%m/%Y' }.fetch(@config['date_format'], '%d %b %Y')
    Time.iso8601(value).in_time_zone(@config['timezone']).strftime(format)
  end
  def summary_text(value, limit = 160)
    plain = value.to_s
    text(plain.length > limit ? "#{plain.first(limit - 1)}…" : plain)
  end
  def table
    if @kind == 'mentor'
      headings = ['Mentor / contact', 'Expertise¹', 'Programs¹', 'Mentees', 'Sessions', 'Rating', 'Status', 'Joined']
      widths = [166, 130, 135, 52, 53, 46, 77, @pdf.bounds.width - 659]
      rows = @rows.map do |row|
        contact = "<b>#{text(row[:name])}</b>\n#{text(row[:email])}\n#{text(row[:phone])}\n<font size='6' color='64748B'>NH-#{row[:id]} · #{row[:verified] ? 'Profile verified' : 'Not verified'}</font>"
        [contact, summary_text(row[:expertise]), summary_text(row[:programs]), row[:mentees].to_s, row[:completed_sessions].to_s, row[:rating] ? "#{row[:rating]} / 5" : '—', text(row[:status].humanize), date(row[:joined])]
      end
    else
      headings = ['Mentee / contact', 'Program', 'Assigned mentor', 'Progress', 'Sessions', 'Status', 'Joined']
      widths = [190, 155, 135, 65, 60, 80, @pdf.bounds.width - 685]
      rows = @rows.map do |row|
        context = [row[:school], row[:grade]].compact_blank.join(' · ')
        contact = "<b>#{text(row[:full_name])}</b>\n#{text(row[:email])}\n#{text(row[:phone_number])}\n<font size='6' color='64748B'>NH-#{row[:id]}#{context.present? ? ' · ' + summary_text(context, 100) : ''}</font>"
        [contact, text(row[:program]), text(row[:mentor]), "#{row[:progress]}%", row[:completed_sessions].to_s, text(row[:status].humanize), date(row[:joined_at])]
      end
    end
    @pdf.table([headings] + rows, header: true, column_widths: widths, width: @pdf.bounds.width, row_colors: ['FFFFFF', 'FAF8FF'], cell_style: { inline_format: true, size: 7, padding: [8, 6], text_color: INK, border_width: 0.4, border_color: 'EDE9F6', borders: [:bottom], leading: 3 }) do |table|
      table.row(0).background_color = PURPLE
      table.row(0).text_color = 'FFFFFF'
      table.row(0).font_style = :bold
      table.row(0).size = 7
    end
    @pdf.move_down(10)
    @pdf.fill_color(MUTED)
    @pdf.text('¹ Expertise and program lists are shortened for print where needed. CSV includes the full values.', size: 7) if @kind == 'mentor'
  end
end
