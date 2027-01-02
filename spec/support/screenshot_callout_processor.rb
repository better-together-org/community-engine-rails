# frozen_string_literal: true

require 'erb'
require 'fileutils'
require 'tempfile'
begin
  require 'vips'
rescue LoadError
  # vips may not be available in test environment
end

module BetterTogether # :nodoc:
  # Annotates documentation screenshots without covering them: each target gets an outline and a number, and the
  # matching text goes in a panel added beside the screenshot (below it when the screenshot is narrow).
  module ScreenshotCalloutProcessor # :nodoc:
    extend self

    NARROW_WIDTH = 900
    SIDE_PANEL_WIDTH = 420
    PADDING = 20
    BADGE_RADIUS = 15
    OUTLINE_GAP = 4
    TITLE_FONT_SIZE = 24
    BODY_FONT_SIZE = 19
    TITLE_LINE_HEIGHT = 30
    BODY_LINE_HEIGHT = 26
    ENTRY_GAP = 28
    ACCENT = '#0d6efd'
    PANEL_COLOUR = [238, 244, 255, 255].freeze

    def process(image_path, callouts:)
      # Read once into memory: the badge placement samples pixels, and a random-access load
      # would stay in libvips' cache and serve the unprocessed file to later readers.
      base = Vips::Image.new_from_file(image_path.to_s, access: :sequential).copy_memory
      prepared = prepare_callouts(callouts, base.width, base.height)
      return [] if prepared.empty?

      write_processed_image(draw(base, mark_targets(base, prepared)), image_path)
      prepared
    end

    private

    def draw(base, callouts)
      base = base.bandjoin(255) unless base.has_alpha?
      canvas = extend_canvas(base, callouts)
      svg = build_overlay_svg(canvas.width, canvas.height, callouts)
      overlay = with_svg_load_allowed { Vips::Image.svgload_buffer(svg) }
      canvas.composite2(overlay, :over)
    end

    # The image_processing gem calls Vips.block_untrusted(true) as a security default
    # whenever ActiveStorage's :vips variant processor loads (guarding against malicious
    # *user-uploaded* SVGs) — this blocks svgload_buffer process-wide for every caller,
    # including this one. The overlay SVG here is entirely self-generated from callout
    # coordinates, never user input, so it's safe to temporarily lift the block for this
    # one call and restore it immediately after.
    def with_svg_load_allowed
      return yield unless defined?(::Vips) && ::Vips.respond_to?(:block_untrusted)

      ::Vips.block_untrusted(false)
      yield
    ensure
      ::Vips.block_untrusted(true) if defined?(::Vips) && ::Vips.respond_to?(:block_untrusted)
    end

    # Numbers the callouts whose targets are on screen and lays their text out in the panel.
    def prepare_callouts(callouts, image_width, image_height)
      narrow = image_width < NARROW_WIDTH
      panel = { x: narrow ? 0 : image_width, y: narrow ? image_height : 0,
                width: narrow ? image_width : SIDE_PANEL_WIDTH }
      next_y = panel[:y] + PADDING

      visible_callouts(callouts, image_width, image_height).map.with_index(1) do |callout, number|
        placement = place_entry(callout, panel, next_y, narrow ? 'below' : 'right')
        next_y += placement[:height] + ENTRY_GAP
        callout.merge(number:, placement:)
      end
    end

    def visible_callouts(callouts, image_width, image_height)
      Array(callouts).filter_map do |callout|
        normalized = normalize_callout(callout)
        target = clip_rect(normalized[:target], image_width, image_height)
        next unless target

        avoid = clip_rect(normalized[:avoid], image_width, image_height) || target
        normalized.merge(target:, avoid:)
      end
    end

    def place_entry(callout, panel, top, side)
      width = panel[:width] - (PADDING * 2)
      lines = entry_text(callout, width - text_indent)

      { side:, x: panel[:x] + PADDING, y: top, width:, height: entry_height(lines), **lines }
    end

    def entry_text(callout, width)
      { title_lines: wrap_text(callout[:title].to_s, chars_per_line(width, TITLE_FONT_SIZE)),
        body_lines: bullet_lines(callout[:bullets], chars_per_line(width, BODY_FONT_SIZE)) }
    end

    def entry_height(lines)
      (lines[:title_lines].size * TITLE_LINE_HEIGHT) + 10 + (lines[:body_lines].size * BODY_LINE_HEIGHT)
    end

    def bullet_lines(bullets, max_chars)
      bullets.flat_map { |bullet| wrap_text("• #{bullet}", max_chars) }
    end

    # Room for the number badge to the left of an entry's text.
    def text_indent
      (BADGE_RADIUS * 2) + 12
    end

    def extend_canvas(base, callouts)
      last = callouts.last[:placement]
      bottom = last[:y] + last[:height] + PADDING
      width = last[:side] == 'right' ? base.width + SIDE_PANEL_WIDTH : base.width
      base.embed(0, 0, width, [base.height, bottom].max, extend: :background, background: PANEL_COLOUR)
    end

    def normalize_callout(callout)
      {
        selector: callout[:selector] || callout['selector'],
        title: callout[:title] || callout['title'],
        bullets: Array(callout[:bullets] || callout['bullets']).map(&:to_s),
        target: symbolize_hash(callout[:target] || callout['target']),
        avoid: symbolize_hash(callout[:avoid] || callout['avoid'])
      }
    end

    def symbolize_hash(hash)
      hash.to_h.transform_keys(&:to_sym)
    end

    # rubocop:disable-next Metrics/AbcSize, Metrics/MethodLength
    def clip_rect(rect, image_width, image_height)
      return if rect.blank?

      x = [rect[:x].to_f, 0].max
      y = [rect[:y].to_f, 0].max
      width = [rect[:width].to_f, image_width - x].min
      height = [rect[:height].to_f, image_height - y].min
      return if width <= 0 || height <= 0

      { x:, y:, width:, height:, right: x + width, bottom: y + height,
        center_x: x + (width / 2.0), center_y: y + (height / 2.0) }
    end

    def chars_per_line(width, font_size)
      [(width / (font_size * 0.56)).floor, 18].max
    end

    def wrap_text(text, max_chars)
      return [''] if text.blank?

      text.split(/\s+/).each_with_object(['']) do |word, lines|
        candidate = [lines.last, word].reject(&:blank?).join(' ')
        if candidate.length <= max_chars
          lines[-1] = candidate
        else
          lines << word
        end
      end
    end

    def build_overlay_svg(width, height, callouts)
      parts = callouts.map { |callout| target_svg(callout) } + callouts.map { |callout| entry_svg(callout) }
      "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"#{width}\" height=\"#{height}\" " \
        "viewBox=\"0 0 #{width} #{height}\">#{parts.join("\n")}</svg>"
    end

    # The outline sits just outside the target, with its number beside it.
    def target_svg(callout)
      outline = callout[:outline]

      "<rect x=\"#{outline[:x]}\" y=\"#{outline[:y]}\" width=\"#{outline[:width]}\" " \
      "height=\"#{outline[:height]}\" rx=\"8\" fill=\"none\" stroke=\"#{ACCENT}\" stroke-width=\"4\" />" +
        badge_svg(callout[:number], *callout[:badge])
    end

    # Chooses the outline and badge position for each callout on this screenshot.
    def mark_targets(image, callouts)
      callouts.map do |callout|
        outline = outline_rect(callout[:target], image.width, image.height)
        callout.merge(outline:, badge: badge_center(image, outline))
      end
    end

    # The badge never sits on the outline's inside. Of the places around it, take the
    # plainest one, so the number covers as little of the neighbouring page as possible.
    def badge_center(image, outline)
      places = badge_places(outline).select { |x, y| badge_fits?(image, x, y) }
      return [BADGE_RADIUS, BADGE_RADIUS] if places.empty?

      places.min_by { |x, y| busyness(image, x, y) }
    end

    # Left, above, below, right and above the far end, in order of preference.
    def badge_places(outline)
      left, top, width, height = outline.values_at(:x, :y, :width, :height)
      [[left - BADGE_RADIUS, top + BADGE_RADIUS],
       [left + BADGE_RADIUS, top - BADGE_RADIUS],
       [left + BADGE_RADIUS, top + height + BADGE_RADIUS],
       [left + width + BADGE_RADIUS, top + BADGE_RADIUS],
       [left + width - BADGE_RADIUS, top - BADGE_RADIUS]]
    end

    def badge_fits?(image, center_x, center_y)
      center_x.between?(BADGE_RADIUS, image.width - BADGE_RADIUS) &&
        center_y.between?(BADGE_RADIUS, image.height - BADGE_RADIUS)
    end

    def busyness(image, center_x, center_y)
      size = BADGE_RADIUS * 2
      image.crop((center_x - BADGE_RADIUS).floor, (center_y - BADGE_RADIUS).floor, size, size).deviate
    end

    def outline_rect(target, image_width, image_height)
      left, top = target.values_at(:x, :y).map { |edge| [edge - OUTLINE_GAP, 2].max }
      right = [target[:right] + OUTLINE_GAP, image_width - 2].min
      bottom = [target[:bottom] + OUTLINE_GAP, image_height - 2].min

      { x: left, y: top, width: right - left, height: bottom - top }
    end

    def badge_svg(number, center_x, center_y)
      "<circle cx=\"#{center_x}\" cy=\"#{center_y}\" r=\"#{BADGE_RADIUS}\" fill=\"#{ACCENT}\" />" \
        "<text x=\"#{center_x}\" y=\"#{center_y + 7}\" fill=\"#ffffff\" font-family=\"Inter, Arial, sans-serif\" " \
        "font-size=\"20\" font-weight=\"700\" text-anchor=\"middle\">#{number}</text>"
    end

    def entry_svg(callout)
      placement = callout[:placement]

      badge_svg(callout[:number], placement[:x] + BADGE_RADIUS, placement[:y] + BADGE_RADIUS) +
        "<text fill=\"#082c61\" font-family=\"Inter, Arial, sans-serif\">#{entry_lines(placement).join}</text>"
    end

    def entry_lines(placement)
      left = placement[:x] + text_indent
      title_top = placement[:y] + TITLE_FONT_SIZE
      body_top = title_top + (placement[:title_lines].size * TITLE_LINE_HEIGHT) + 10

      text_lines(placement[:title_lines], left, title_top, TITLE_LINE_HEIGHT, TITLE_FONT_SIZE, 700) +
        text_lines(placement[:body_lines], left, body_top, BODY_LINE_HEIGHT, BODY_FONT_SIZE, 500)
    end

    # rubocop:disable-next Metrics/ParameterLists
    def text_lines(lines, x_position, top, line_height, font_size, weight)
      lines.each_with_index.map do |line, index|
        "<tspan x=\"#{x_position}\" y=\"#{top + (index * line_height)}\" font-size=\"#{font_size}\" " \
          "font-weight=\"#{weight}\">#{ERB::Util.html_escape(line)}</tspan>"
      end
    end

    def write_processed_image(image, image_path)
      Tempfile.create(['docs-callout', '.png'], File.dirname(image_path.to_s)) do |file|
        image.write_to_file(file.path)
        File.chmod(0o644, file.path)
        FileUtils.mv(file.path, image_path.to_s)
        File.chmod(0o644, image_path.to_s)
      end
    end
  end
end
