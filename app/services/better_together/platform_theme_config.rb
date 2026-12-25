# frozen_string_literal: true

module BetterTogether
  # Per-platform theme settings stored in Platform#settings['theme'].
  # Sanitizes and validates values, computes WCAG contrast ratios and renders
  # the CSS custom properties that the platform Css block can still override.
  class PlatformThemeConfig # rubocop:disable Metrics/ClassLength
    COLOR_KEYS = %w[primary primary_text accent accent_dark page_bg band body_text link
                    navbar_bg navbar_link footer_bg footer_link].freeze
    # Colours a theme may leave out; the page falls back to its other colours for them.
    OPTIONAL_COLOR_KEYS = %w[section_nav_bg section_nav_text section_nav_border secondary secondary_text
                             nav_active_bg nav_active_text footer_border heading].freeze
    ALL_COLOR_KEYS = (COLOR_KEYS + OPTIONAL_COLOR_KEYS).freeze
    THEMES_PATH = BetterTogether::Engine.root.join('config/platform_themes.yml')
    FONT_STACKS = {
      'system' => 'system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
      'tahoma' => 'Tahoma, Verdana, Segoe, sans-serif',
      'georgia' => 'Georgia, "Times New Roman", Times, serif',
      'monospace' => 'ui-monospace, SFMono-Regular, Menlo, Consolas, monospace'
    }.freeze
    RADII = { 'none' => '0', 'small' => '0.25rem', 'medium' => '0.5rem', 'large' => '1rem' }.freeze
    HEADING_SIZES = { 'compact' => %w[2rem 1.5rem 1.17rem], 'large' => %w[3rem 2.25rem 1.75rem] }.freeze
    CONTENT_WIDTHS = { 'narrow' => '860px', 'standard' => '1000px', 'wide' => '1320px' }.freeze
    # Settings chosen from a fixed list, with the values each accepts.
    CHOICES = { 'heading_size' => HEADING_SIZES.keys, 'email_link_icon' => %w[enabled disabled],
                'content_width' => CONTENT_WIDTHS.keys, 'header_layout' => %w[standard banner] }.freeze
    DARK_COLOR_KEYS = ALL_COLOR_KEYS.map { |key| "dark_#{key}" }.freeze
    MODE_KEYS = %w[dark_mode default_mode dark_source].freeze
    COLOR_MODES = %w[auto light dark].freeze
    KEYS = (ALL_COLOR_KEYS + DARK_COLOR_KEYS + MODE_KEYS + %w[font radius preset] + CHOICES.keys).freeze
    HEX = /\A#\h{6}\z/
    AA_NORMAL = 4.5
    AAA_NORMAL = 7.0
    AA_NON_TEXT = 3.0
    # Foreground, background and the minimum ratio: 4.5 for text, 3 for the accent used as a focus ring.
    CONTRAST_PAIRS = [
      ['primary_text', 'primary', AA_NORMAL], ['navbar_link', 'navbar_bg', AA_NORMAL],
      ['footer_link', 'footer_bg', AA_NORMAL], ['body_text', 'page_bg', AA_NORMAL],
      ['body_text', 'band', AA_NORMAL], ['link', 'page_bg', AA_NORMAL], ['link', 'band', AA_NORMAL],
      ['accent_dark', 'page_bg', AA_NORMAL], ['accent', 'page_bg', AA_NON_TEXT]
    ].freeze
    # Checked only when a theme sets these colours.
    OPTIONAL_CONTRAST_PAIRS = [['section_nav_text', 'section_nav_bg', AA_NORMAL],
                               ['secondary_text', 'secondary', AA_NORMAL],
                               ['nav_active_text', 'nav_active_bg', AA_NORMAL], ['heading', 'page_bg', AA_NORMAL]].freeze
    ALL_CONTRAST_PAIRS = (CONTRAST_PAIRS + OPTIONAL_CONTRAST_PAIRS).freeze
    DEFAULT_PAGE_BG = '#ffffff'
    # Bootstrap 5.3 dark surfaces, used as the backdrop for pairs whose background is unset.
    DARK_DEFAULT_PAGE_BG = '#212529'
    DARK_DEFAULT_BAND = '#2b3035'
    # Target lightness for derived dark backgrounds.
    DARK_BACKGROUND_LIGHTNESS = { 'page_bg' => 0.09, 'band' => 0.14, 'navbar_bg' => 0.12, 'footer_bg' => 0.06,
                                  'section_nav_bg' => 0.14 }.freeze

    THEME_ID_FORMAT = /\A[a-z][a-z0-9_]*\z/

    # All selectable themes keyed by id: the built-ins (config/platform_themes.yml), then the host app's
    # config/platform_themes.yml, then themes added with .register_theme. Host themes may not reuse a built-in id.
    def self.themes
      builtin_themes.merge(registered_themes).freeze
    end

    def self.builtin_themes
      @builtin_themes ||= YAML.load_file(THEMES_PATH).freeze
    end

    def self.registered_themes
      @registered_themes ||= {}
    end

    # Adds a theme for host apps and extension gems. tokens use the same keys as the built-ins; name and
    # description are optional literals, otherwise better_together.platforms.theme.presets.<id>.* is used.
    # dark: is an optional hand-tuned hash of dark colour tokens (plain keys, e.g. page_bg); when omitted,
    # or for any colour it leaves out, dark tokens are derived from the light ones (see .derive_dark).
    def self.register_theme(id, tokens, name: nil, description: nil, dark: nil)
      id = id.to_s
      clean = validated_theme_tokens(id, tokens)
      clean = clean.merge('dark' => validated_dark_tokens(id, dark)) if dark.present?
      theme_labels[id] = { name:, description: }.compact
      registered_themes[id] = clean.freeze
    end

    def self.validated_theme_tokens(id, tokens)
      raise ArgumentError, "invalid theme id #{id.inspect}" unless THEME_ID_FORMAT.match?(id)
      raise ArgumentError, "theme id #{id.inspect} is a built-in theme" if builtin_themes.key?(id)

      clean = sanitize(tokens).except('preset')
      problem = theme_problem(clean)
      raise ArgumentError, "theme #{id}: #{problem}" if problem

      clean
    end

    def self.validated_dark_tokens(id, dark)
      dark = dark.to_h.stringify_keys.transform_values { |v| v.to_s.strip.downcase }
      problem = dark_problem(dark)
      raise ArgumentError, "theme #{id}: #{problem}" if problem

      dark
    end

    def self.dark_problem(dark)
      unknown = dark.keys - ALL_COLOR_KEYS
      return "unknown dark tokens #{unknown.join(', ')}" if unknown.any?

      invalid = dark.reject { |_, v| HEX.match?(v) }.keys
      "invalid dark #{invalid.join(', ')}" if invalid.any?
    end

    def self.theme_problem(clean)
      invalid = errors_for(clean).map(&:first)
      missing = COLOR_KEYS - clean.keys
      return "invalid #{invalid.join(', ')}" if invalid.any?

      "missing #{missing.join(', ')}" if missing.any?
    end

    # Loads a YAML file of themes (id => tokens, optional name/description keys), as the built-in file does.
    def self.register_themes_from(path)
      YAML.safe_load_file(path).each do |id, tokens|
        tokens = tokens.dup
        register_theme(id, tokens, name: tokens.delete('name'), description: tokens.delete('description'),
                                   dark: tokens.delete('dark'))
      end
    end

    def self.theme_labels
      @theme_labels ||= {}
    end

    def self.theme_name(id)
      theme_labels.dig(id.to_s, :name) ||
        I18n.t("better_together.platforms.theme.presets.#{id}.name", default: id.to_s.humanize)
    end

    def self.theme_description(id)
      theme_labels.dig(id.to_s, :description) ||
        I18n.t("better_together.platforms.theme.presets.#{id}.description", default: '')
    end

    # Contrast pairs of a theme below their minimum, as [foreground, background, ratio]; use in host specs.
    def self.contrast_failures(id)
      tokens = themes.fetch(id.to_s)
      optional = OPTIONAL_CONTRAST_PAIRS.select { |fg, bg, _| tokens[fg] && tokens[bg] }
      (CONTRAST_PAIRS + optional).filter_map do |fg, bg, minimum|
        ratio = contrast_ratio(tokens[fg], tokens[bg])
        [fg, bg, ratio] if ratio.nil? || ratio < minimum
      end
    end

    def self.reset_registered_themes!
      @registered_themes = {}
      @theme_labels = {}
    end

    # A built-in theme as form values: light tokens, font and radius plus its explicit dark_* tokens.
    def self.flat_theme(id)
      theme = themes.fetch(id)
      dark = (theme['dark'] || {}).transform_keys { |key| "dark_#{key}" }
      theme.except('dark').merge(dark).merge('dark_source' => dark.any? ? 'custom' : 'derive')
    end

    # Style rules for a person's chosen theme. dark_mode_enabled mirrors the platform's switch, or is true
    # when the person picked a colour mode themselves (that choice is never gated by the platform).
    def self.user_css(id, dark_mode_enabled: true)
      new(flat_theme(id.to_s).merge('dark_mode' => dark_mode_enabled ? 'enabled' : 'disabled')).to_css
    end

    # Per-theme data for the live preview in a person's settings: light and dark custom properties plus
    # font and radius, and any contrast failures of the light tokens.
    def self.preview_data(id, config = nil)
      config ||= new(flat_theme(id.to_s))
      { light: config.css_variables, dark: config.dark_values.transform_keys { |k| "--bts-#{k.dasherize}" },
        failures: id.present? && themes.key?(id.to_s) ? contrast_failures(id.to_s).size : 0 }
    end

    # Normalizes raw form or stored values to a hash with only known keys and non-blank values.
    def self.sanitize(raw)
      hash = raw.respond_to?(:to_unsafe_h) ? raw.to_unsafe_h : raw.to_h
      hash.stringify_keys.slice(*KEYS).transform_values { |v| v.to_s.strip.downcase }.compact_blank
    end

    # The [key, value] pairs that are not acceptable.
    def self.errors_for(values)
      values.select { |key, value| invalid_value?(key, value) }.to_a
    end

    def self.invalid_value?(key, value)
      allowed = allowed_values(key)
      allowed ? allowed.exclude?(value) : !HEX.match?(value)
    end

    # The accepted values of a setting chosen from a list; nil for colours.
    def self.allowed_values(key)
      case key
      when 'preset' then themes.keys
      when 'dark_mode' then %w[enabled disabled]
      when 'default_mode' then COLOR_MODES
      when 'dark_source' then %w[derive custom]
      when 'font' then FONT_STACKS.keys
      when 'radius' then RADII.keys
      else CHOICES[key]
      end
    end

    # WCAG 2.x contrast ratio between two #rrggbb colours, or nil when either is invalid.
    # { 'body_text' => '#3b2a20' } becomes { '--bts-body-text' => '#3b2a20', '--bts-body-text-rgb' => '59, 42, 32' }.
    def self.with_rgb_companions(tokens)
      tokens.each_with_object({}) do |(key, value), vars|
        name = "--bts-#{key.dasherize}"
        vars[name] = value
        vars["#{name}-rgb"] = value.delete('#').scan(/../).map { |pair| pair.to_i(16) }.join(', ') if RGB_KEYS.include?(key) && HEX.match?(value)
      end
    end

    def self.contrast_ratio(foreground, background)
      return unless HEX.match?(foreground.to_s) && HEX.match?(background.to_s)

      lighter, darker = [luminance(foreground), luminance(background)].sort.reverse
      ((lighter + 0.05) / (darker + 0.05)).round(2)
    end

    def self.luminance(hex)
      r, g, b = hex.delete('#').scan(/../).map { |c| channel(c.hex / 255.0) }
      (0.2126 * r) + (0.7152 * g) + (0.0722 * b)
    end

    def self.channel(value)
      value <= 0.03928 ? value / 12.92 : ((value + 0.055) / 1.055)**2.4
    end

    # Derives a dark token set from light tokens. Only keys present in +light+ are produced, and every
    # pair in CONTRAST_PAIRS that involves them meets its minimum against the derived backgrounds.
    def self.derive_dark(light)
      light = light.slice(*ALL_COLOR_KEYS).select { |_, v| HEX.match?(v.to_s) }
      dark = DARK_BACKGROUND_LIGHTNESS.filter_map do |key, lightness|
        [key, shift_lightness(light[key], lightness, saturation_scale: 0.6)] if light[key]
      end.to_h
      page = dark['page_bg'] || DARK_DEFAULT_PAGE_BG
      band = dark['band'] || DARK_DEFAULT_BAND
      dark.merge!(derive_dark_foregrounds(light, dark, page, band))
    end

    # key => [starting lightness, backgrounds it must clear, minimum ratio, saturation scale]
    DARK_FOREGROUNDS = {
      'body_text' => [0.9, %w[page_bg band], AA_NORMAL, 0.3], 'link' => [0.72, %w[page_bg band], AA_NORMAL, 1.0],
      'accent_dark' => [0.7, %w[page_bg], AA_NORMAL, 1.0], 'accent' => [0.6, %w[page_bg], AA_NON_TEXT, 1.0],
      'navbar_link' => [0.93, %w[navbar_bg], AA_NORMAL, 0.3],
      'section_nav_text' => [0.93, %w[section_nav_bg], AA_NORMAL, 0.3],
      'heading' => [0.92, %w[page_bg band], AA_NORMAL, 0.3],
      'section_nav_border' => [0.6, %w[page_bg], AA_NON_TEXT, 1.0], 'footer_link' => [0.93, %w[footer_bg], AA_NORMAL, 0.3]
    }.freeze

    def self.derive_dark_foregrounds(light, dark, page, band)
      surfaces = dark.merge('page_bg' => page, 'band' => band)
      out = DARK_FOREGROUNDS.filter_map do |key, (target, backs, minimum, scale)|
        next unless light[key]

        backgrounds = backs.map { |back| surfaces[back] || page }
        [key, lift(light[key], target, backgrounds, minimum, scale)]
      end.to_h
      out.merge!(derive_dark_primary(light), derive_dark_secondary(light))
    end

    def self.derive_dark_primary(light)
      return {} unless light['primary']

      primary = shift_lightness(light['primary'], 0.65)
      primary = shift_lightness(primary, hsl(primary)[2] + 0.03) while contrast_ratio('#000000', primary) < AA_NORMAL && hsl(primary)[2] < 1
      { 'primary' => primary, 'primary_text' => '#000000' }
    end

    def self.derive_dark_secondary(light)
      return {} unless light['secondary']

      secondary = lift(light['secondary'], 0.65, ['#000000'], AA_NORMAL)
      { 'secondary' => secondary, 'secondary_text' => '#000000' }
    end

    # Raises lightness from +target+ until +hex+ meets +minimum+ against every background.
    def self.lift(hex, target, backgrounds, minimum, saturation_scale = 1.0)
      color = shift_lightness(hex, target, saturation_scale:)
      while backgrounds.any? { |bg| contrast_ratio(color, bg) < minimum }
        lightness = hsl(color)[2]
        return '#ffffff' if lightness >= 1

        color = shift_lightness(color, [lightness + 0.02, 1.0].min)
      end
      color
    end

    def self.shift_lightness(hex, lightness, saturation_scale: 1.0)
      h, s, = hsl(hex)
      hsl_to_hex(h, s * saturation_scale, lightness)
    end

    def self.hsl(hex) # rubocop:disable Metrics/AbcSize
      r, g, b = hex.delete('#').scan(/../).map { |c| c.hex / 255.0 }
      max = [r, g, b].max
      min = [r, g, b].min
      l = (max + min) / 2
      return [0.0, 0.0, l] if max == min

      d = max - min
      s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
      h = case max
          when r then ((g - b) / d) + (g < b ? 6 : 0)
          when g then ((b - r) / d) + 2
          else ((r - g) / d) + 4
          end
      [h / 6, s, l]
    end

    def self.hsl_to_hex(hue, saturation, lightness) # rubocop:disable Metrics/AbcSize
      q = lightness < 0.5 ? lightness * (1 + saturation) : lightness + saturation - (lightness * saturation)
      p = (2 * lightness) - q
      rgb = [hue + (1.0 / 3), hue, hue - (1.0 / 3)].map { |t| format('%02x', (hue_to_channel(p, q, t % 1.0) * 255).round) }
      "##{rgb.join}"
    end

    def self.hue_to_channel(low, high, turn)
      return low + ((high - low) * 6 * turn) if turn < 1.0 / 6
      return high if turn < 0.5
      return low + ((high - low) * ((2.0 / 3) - turn) * 6) if turn < 2.0 / 3

      low
    end

    # Tokens that also get an "r, g, b" companion (--bts-<key>-rgb) so Bootstrap's rgba(var(--bs-*-rgb), alpha)
    # utilities (links, secondary text, borders) follow the theme in either colour mode.
    RGB_KEYS = %w[body_text page_bg link primary secondary].freeze

    # Bootstrap 5.3's dark-mode emphasis, subtle and border colours. A theme whose own light page colour is dark (the
    # built-in dark theme) shown in light mode keeps Bootstrap's light-mode values for these, which leaves red or
    # blue "emphasis" text dark on dark, so it gets this set in both modes.
    DARK_PAGE_LUMINANCE = 0.18
    DARK_SURFACE_CSS = '[data-bs-theme="light"] { color-scheme: dark; ' \
                       '--bs-primary-text-emphasis: #6ea8fe; --bs-secondary-text-emphasis: #a7acb1; ' \
                       '--bs-success-text-emphasis: #75b798; --bs-info-text-emphasis: #6edff6; ' \
                       '--bs-warning-text-emphasis: #ffda6a; --bs-danger-text-emphasis: #ea868f; ' \
                       '--bs-primary-bg-subtle: #031633; --bs-secondary-bg-subtle: #161719; ' \
                       '--bs-success-bg-subtle: #051b11; --bs-info-bg-subtle: #032830; ' \
                       '--bs-warning-bg-subtle: #332701; --bs-danger-bg-subtle: #2c0b0e; ' \
                       '--bs-primary-border-subtle: #084298; --bs-secondary-border-subtle: #41464b; ' \
                       '--bs-success-border-subtle: #0f5132; --bs-info-border-subtle: #087990; ' \
                       '--bs-warning-border-subtle: #997404; --bs-danger-border-subtle: #842029; }'

    NAVBAR_LINK_SELECTORS = ['.navbar .nav-link', '.navbar .navbar-brand', '.navbar .navbar-text',
                             '.navbar .btn-link', '#main-nav a:not(.btn):not(.dropdown-item):not(.dropdown-menu a)'].join(', ').freeze
    # Header and footer menus are page surfaces. :root lifts these over host rules that paint a menu with the
    # header colour (#main-nav .dropdown-menu), which left body-coloured items dark on a dark header in light mode.
    MENU_SURFACES = ['#main-nav', '#app-footer', '#mobile-bar'].map { |bar| ":root #{bar} .dropdown-menu" }.freeze
    MENU_SURFACE_SELECTORS = MENU_SURFACES.join(', ').freeze
    MENU_LINK_SELECTORS = MENU_SURFACES.map { |menu| "#{menu} a:not(.dropdown-item):not(.btn):not(.nav-link)" }.join(', ').freeze
    FOOTER_LINK_SELECTORS = ['footer a:not(.dropdown-item)', 'footer .nav-link', 'footer .navbar-text',
                             'footer .navbar-brand', '#app-footer a:not(.dropdown-item)', '#app-footer .nav-link',
                             '#app-footer .navbar-text'].join(', ').freeze

    # Outline buttons keep the page's text colour, readable in either colour mode; the border carries the theme.
    def self.outline_button_rule(token)
      colour = "var(--bts-#{token})"
      text = "var(--bts-#{token}-text, #fff)"
      ".btn-outline-#{token} { --bs-btn-color: var(--bs-emphasis-color); --bs-btn-border-color: #{colour}; " \
        "--bs-btn-hover-bg: #{colour}; --bs-btn-hover-border-color: #{colour}; --bs-btn-hover-color: #{text}; " \
        "--bs-btn-active-bg: #{colour}; --bs-btn-active-border-color: #{colour}; --bs-btn-active-color: #{text}; }"
    end
    private_class_method :outline_button_rule

    # Each rule is emitted only when its token is set. They override the neutral Bootstrap colours and the
    # light-only colours baked into the engine and host stylesheets, so a theme reads correctly whichever colour
    # mode is active (a dark theme shown in light mode, or a light theme in dark mode).
    RULES = {
      'primary' => ':root { --bs-primary: var(--bts-primary); --bs-primary-rgb: var(--bts-primary-rgb); } ' \
                   '.btn-primary { --bs-btn-bg: var(--bts-primary); --bs-btn-border-color: var(--bts-primary); ' \
                   '--bs-btn-color: var(--bts-primary-text, #fff); --bs-btn-hover-bg: var(--bts-primary); ' \
                   '--bs-btn-hover-border-color: var(--bts-primary); --bs-btn-hover-color: var(--bts-primary-text, #fff); ' \
                   '--bs-btn-active-bg: var(--bts-primary); --bs-btn-active-border-color: var(--bts-primary); ' \
                   '--bs-btn-active-color: var(--bts-primary-text, #fff); } ' \
                   '.btn-primary:hover { filter: brightness(0.9); } ' \
                   '.nav-pills { --bs-nav-pills-link-active-bg: var(--bts-primary); ' \
                   '--bs-nav-pills-link-active-color: var(--bts-primary-text, #fff); } ' \
                   '.badge.text-bg-primary, .badge.bg-primary { background-color: var(--bts-primary) !important; ' \
                   'color: var(--bts-primary-text, #fff) !important; } ' \
                   "#{outline_button_rule('primary')}",
      'accent' => ':focus-visible { outline: 2px solid var(--bts-accent); outline-offset: 2px; } ' \
                  '.alert-primary { --bs-alert-border-color: var(--bts-accent); }',
      'accent_dark' => '.btn-secondary { --bs-btn-bg: var(--bts-accent-dark); --bs-btn-border-color: var(--bts-accent-dark); ' \
                       '--bs-btn-color: var(--bts-page-bg, #fff); } ' \
                       ':root { --bts-share-hover: var(--bts-accent-dark); ' \
                       '--bts-share-hover-icon: var(--bts-page-bg, var(--bs-body-bg)); }',
      'secondary' => ':root { --bs-secondary: var(--bts-secondary); --bs-secondary-rgb: var(--bts-secondary-rgb); } ' \
                     '.btn-secondary { --bs-btn-bg: var(--bts-secondary); --bs-btn-border-color: var(--bts-secondary); ' \
                     '--bs-btn-color: var(--bts-secondary-text, #fff); --bs-btn-hover-bg: var(--bts-secondary); ' \
                     '--bs-btn-hover-border-color: var(--bts-secondary); ' \
                     '--bs-btn-hover-color: var(--bts-secondary-text, #fff); ' \
                     '--bs-btn-active-bg: var(--bts-secondary); --bs-btn-active-border-color: var(--bts-secondary); ' \
                     '--bs-btn-active-color: var(--bts-secondary-text, #fff); } ' \
                     '.btn-secondary:hover { filter: brightness(0.9); } ' \
                     '.badge.text-bg-secondary, .badge.bg-secondary { ' \
                     'background-color: var(--bts-secondary) !important; ' \
                     'color: var(--bts-secondary-text, #fff) !important; } ' \
                     "#{outline_button_rule('secondary')}",
      'page_bg' => ':root { --bs-body-bg: var(--bts-page-bg); --bs-body-bg-rgb: var(--bts-page-bg-rgb); } ' \
                   'body { background-color: var(--bts-page-bg); } ' \
                   '.dropdown-menu { --bs-dropdown-bg: var(--bts-page-bg); } ' \
                   "#{MENU_SURFACE_SELECTORS} { background-color: var(--bs-dropdown-bg); }",
      'link' => ':root { --bs-link-color: var(--bts-link); --bs-link-color-rgb: var(--bts-link-rgb); ' \
                '--bs-link-hover-color: var(--bts-link); --bs-link-hover-color-rgb: var(--bts-link-rgb); } ' \
                ':not(.navbar):not(footer) > .nav-tabs .nav-link, .nav-pills .nav-link:not(.active), ' \
                '.list-group-item-action:not(.active) { --bs-nav-link-color: var(--bts-link); ' \
                '--bs-nav-link-hover-color: var(--bts-link); } ' \
                "#{MENU_LINK_SELECTORS} { color: var(--bs-link-color); }",
      'body_text' => ':root { --bs-body-color: var(--bts-body-text); --bs-body-color-rgb: var(--bts-body-text-rgb); ' \
                     '--bs-emphasis-color: var(--bts-body-text); --bs-emphasis-color-rgb: var(--bts-body-text-rgb); ' \
                     '--bs-secondary-color: rgba(var(--bts-body-text-rgb), 0.75); ' \
                     '--bs-border-color: rgba(var(--bts-body-text-rgb), 0.25); } ' \
                     'body { color: var(--bts-body-text); } ' \
                     '.dropdown-menu { --bs-dropdown-color: var(--bts-body-text); ' \
                     '--bs-dropdown-border-color: rgba(var(--bts-body-text-rgb), 0.25); } ' \
                     '.dropdown-menu .dropdown-item { --bs-dropdown-link-color: var(--bts-body-text); } ' \
                     "#{MENU_SURFACE_SELECTORS} { color: var(--bs-dropdown-color); }",
      'band' => '.bg-light { background-color: var(--bts-band) !important; } ' \
                ':root { --bs-secondary-bg: var(--bts-band); --bs-tertiary-bg: var(--bts-band); } ' \
                '.alert-primary { --bs-alert-bg: var(--bts-band); --bs-alert-color: var(--bts-body-text); }',
      'navbar_bg' => '.navbar { background-color: var(--bts-navbar-bg); } ' \
                     ':root { --bt-mobile-nav-bg: var(--bts-navbar-bg); } ' \
                     '#main-nav { background: var(--bts-navbar-bg); }',
      'navbar_link' => '.navbar { color: var(--bts-navbar-link); --bs-navbar-color: var(--bts-navbar-link); ' \
                       '--bs-navbar-hover-color: var(--bts-navbar-link); ' \
                       '--bs-navbar-active-color: var(--bts-navbar-link); --bs-navbar-brand-color: var(--bts-navbar-link); ' \
                       '--bs-navbar-brand-hover-color: var(--bts-navbar-link); --bs-nav-link-color: var(--bts-navbar-link); ' \
                       '--bs-nav-link-hover-color: var(--bts-navbar-link); } ' \
                       "#{NAVBAR_LINK_SELECTORS} { color: var(--bts-navbar-link); } " \
                       ':root { --bt-mobile-nav-color: var(--bts-navbar-link); ' \
                       '--bt-mobile-nav-hover-color: var(--bts-navbar-link); ' \
                       '--bt-navbar-toggler-color: var(--bts-navbar-link); } ' \
                       '.navbar-toggler { color: var(--bts-navbar-link); border-color: currentColor; } ' \
                       '.navbar-toggler-icon { background-image: none; background-color: currentColor; ' \
                       '-webkit-mask: var(--bs-navbar-toggler-icon-bg) center / 100% no-repeat; ' \
                       'mask: var(--bs-navbar-toggler-icon-bg) center / 100% no-repeat; }',
      'footer_bg' => 'footer, #app-footer { background-color: var(--bts-footer-bg); } ' \
                     'footer .navbar, #app-footer .navbar { background-color: transparent; }',
      'footer_link' => 'footer, #app-footer { color: var(--bts-footer-link); } ' \
                       "#{FOOTER_LINK_SELECTORS} { color: var(--bts-footer-link); } " \
                       'footer .navbar, #app-footer .navbar { --bs-navbar-color: var(--bts-footer-link); ' \
                       '--bs-nav-link-color: var(--bts-footer-link); } ' \
                       'footer .navbar-toggler, #app-footer .navbar-toggler { color: var(--bts-footer-link); }',
      'nav_active_bg' => '#main-nav .navbar-nav a.nav-link.nav-link.active, ' \
                         '#main-nav .navbar-nav a.nav-link.nav-link[aria-current="page"], ' \
                         '#main-nav .navbar-nav a.nav-link.nav-link:hover, ' \
                         '#main-nav .navbar-nav a.nav-link.nav-link:focus-visible, ' \
                         '#main-nav .dropdown-item[aria-current="page"] { background-color: var(--bts-nav-active-bg); ' \
                         'color: var(--bts-nav-active-text, var(--bts-navbar-link)); border-bottom-color: transparent; ' \
                         'border-radius: var(--bs-border-radius); opacity: 1; } ' \
                         '#main-nav .navbar-nav a.nav-link.nav-link { padding-left: 0.8em; padding-right: 0.8em; }',
      'footer_border' => '#app-footer { border-top: 4px solid var(--bts-footer-border); }',
      'heading' => 'main { --bs-heading-color: var(--bts-heading); }',
      'heading_size' => ':where(main) h1 { font-size: var(--bts-h1-size); } ' \
                        ':where(main) h2 { font-size: var(--bts-h2-size); } ' \
                        ':where(main) h3 { font-size: var(--bts-h3-size); }',
      'content_width' => 'main .container { max-width: min(100%, var(--bts-content-width)); }',
      'email_link_icon' => '.trix-content a[href^="mailto:"]:not(:has(i))::before, ' \
                           '.content_rich_text a[href^="mailto:"]:not(:has(i))::before { content: none; margin: 0; }',
      'font' => 'body, h1, h2, h3, h4, h5, h6, p { font-family: var(--bts-font); }',
      'radius' => ':root { --bs-border-radius: var(--bts-radius); }'
    }.freeze

    attr_reader :values

    def initialize(raw = {})
      @values = self.class.sanitize(raw)
    end

    def blank? = values.empty?

    def dark_mode_enabled? = self['dark_mode'] != 'disabled'

    # auto follows the visitor's system preference.
    def default_mode = self['default_mode'] || 'auto'

    def custom_dark? = self['dark_source'] == 'custom'

    # Dark tokens by plain key. Only colours that have a light value get a dark one. Custom tokens win;
    # anything not supplied (or all of it, when deriving) comes from derive_dark.
    def dark_values
      light = values.slice(*ALL_COLOR_KEYS)
      derived = self.class.derive_dark(light)
      return derived unless custom_dark?

      custom = values.slice(*DARK_COLOR_KEYS).transform_keys { |k| k.delete_prefix('dark_') }
      derived.merge(custom.slice(*light.keys))
    end

    # Dark pairs below their minimum, as [foreground_key, background_key, ratio].
    def low_contrast_pairs_dark
      dark = dark_values
      ALL_CONTRAST_PAIRS.filter_map do |fg, bg, minimum|
        ratio = self.class.contrast_ratio(dark[fg], dark[bg] || (DARK_DEFAULT_PAGE_BG if bg == 'page_bg'))
        [fg, bg, ratio] if ratio && ratio < minimum
      end
    end

    def [](key) = values[key.to_s]

    # Pairs below their minimum, as [foreground_key, background_key, ratio]; unset pairs are skipped.
    def low_contrast_pairs
      ALL_CONTRAST_PAIRS.filter_map do |fg, bg, minimum|
        ratio = self.class.contrast_ratio(self[fg], self[bg] || (DEFAULT_PAGE_BG if bg == 'page_bg'))
        [fg, bg, ratio] if ratio && ratio < minimum
      end
    end

    def css_variables
      vars = self.class.with_rgb_companions(values.slice(*ALL_COLOR_KEYS))
      vars['--bts-font'] = FONT_STACKS[self['font']] if self['font']
      vars['--bts-radius'] = RADII[self['radius']] if self['radius']
      vars.merge!(size_variables, nav_active_text_variables)
      vars
    end

    # Style rules: variables on :root plus the Bootstrap 5.3 hooks that consume them.
    def to_css(banner_url: nil)
      vars = css_variables
      vars['--bts-header-banner'] = "url(\"#{banner_url}\")" if banner_url.present?
      return '' if vars.empty?

      declarations = vars.map { |name, value| "#{name}: #{value};" }.join(' ')
      css = ":root { #{declarations} }\n"
      css += "#{dark_block}\n" if dark_mode_enabled? && dark_values.any?
      css += "#{DARK_SURFACE_CSS}\n" if dark_page?
      css + consumer_rules
    end

    # True when the theme's own (light-mode) page colour is dark.
    def dark_page?
      page = self['page_bg']
      page.present? && self.class.luminance(page) < DARK_PAGE_LUMINANCE
    end

    private

    # Without a chosen text colour, black or white, whichever reads on the highlight in both colour modes.
    def nav_active_text_variables
      background = self['nav_active_bg']
      return {} if background.blank? || self['nav_active_text'].present?

      text = %w[#000000 #ffffff].max_by { |colour| self.class.contrast_ratio(colour, background) }
      { '--bts-nav-active-text' => text }
    end

    def size_variables
      sizes = HEADING_SIZES.fetch(self['heading_size'], [])
      variables = sizes.each_with_index.to_h { |size, index| ["--bts-h#{index + 1}-size", size] }
      variables['--bts-content-width'] = CONTENT_WIDTHS[self['content_width']] if self['content_width']
      variables
    end

    # Same custom properties under Bootstrap 5.3's dark colour mode.
    def dark_block
      tokens = dark_values
      tokens = tokens.reverse_merge('page_bg' => DARK_DEFAULT_PAGE_BG) if tokens.key?('accent_dark')
      declarations = self.class.with_rgb_companions(tokens).map { |name, value| "#{name}: #{value};" }.join(' ')
      "[data-bs-theme=\"dark\"] { #{declarations} }"
    end

    def consumer_rules
      rules = RULES.slice(*values.keys) # header_layout has no rule: the header renders it
      rules = rules.except('email_link_icon') unless self['email_link_icon'] == 'disabled'
      rules.values.join("\n")
    end
  end
end
