class AdminTheme < Spree::Base
  # A CSS font stack: family names, plain or in single quotes, separated by commas
  # ("Inter, system-ui, sans-serif" or "'Press Start 2P', monospace"). It is written into a
  # <style> tag, so nothing that could end the declaration, the rule or the tag gets through,
  # and an opened quote must be closed.
  FONT_NAME_CHARS = '[a-zA-Z0-9 \\-+.]'.freeze
  FONT_STACK_FORMAT = /\A\s*(?:'#{FONT_NAME_CHARS}+'|#{FONT_NAME_CHARS}+)\s*(?:,\s*(?:'#{FONT_NAME_CHARS}+'|#{FONT_NAME_CHARS}+)\s*)*\z/.freeze
  FONT_STACK_MESSAGE = 'must be font names separated by commas'.freeze

  has_one_attached :logo
  has_one_attached :favicon

  validates :primary_color, :secondary_color, :surface_color,
            :background_color, :text_color, :sidebar_color,
            format: { with: /\A#[0-9a-fA-F]{6}\z/, message: "must be a valid hex color" }
  validates :color_mode, inclusion: { in: %w[light dark system] }
  validates :border_radius, format: { with: /\A\d+px\z/ }
  validates :brand_name, length: { maximum: 100 }
  validates :font_family, format: { with: FONT_STACK_FORMAT, message: FONT_STACK_MESSAGE }
  validates :accent_font_family, format: { with: FONT_STACK_FORMAT, message: FONT_STACK_MESSAGE }, allow_blank: true
  validate  :acceptable_logo
  validate  :acceptable_favicon
  validate  :safe_custom_css

  before_validation -> { self.singleton_guard = 0 }
  # Every save shows at once, whichever client made it (admin page or the mobile admin app).
  after_commit -> { self.class.bust_cache! }

  CACHE_KEY = 'admin_theme/current'.freeze
  CACHE_TTL = 5.minutes

  # Mirrors the column defaults in the create_admin_themes migration. Used to
  # render the admin layout before that migration has run.
  DEFAULTS = {
    brand_name: 'Admin',
    primary_color: '#6366f1',
    secondary_color: '#8b5cf6',
    surface_color: '#1a1a2e',
    background_color: '#0f0f1a',
    text_color: '#e2e8f0',
    sidebar_color: '#16162a',
    border_radius: '8px',
    font_family: 'Inter, system-ui, sans-serif',
    # Badges, counts, small headings, labels and meta lines; blank means font_family.
    accent_font_family: nil,
    color_mode: 'system',
    enable_animations: true,
    custom_css: nil
  }.freeze

  # Stand-in for an ActiveStorage attachment when the table is missing.
  class MissingAttachment
    def attached?
      false
    end
  end

  # Read-only default theme returned while the admin_themes table does not
  # exist yet (e.g. deployed but not migrated), so admin pages still render.
  Fallback = Struct.new(*DEFAULTS.keys, keyword_init: true) do
    def logo
      MissingAttachment.new
    end

    def favicon
      MissingAttachment.new
    end

    def persisted?
      false
    end

    def accent_font
      accent_font_family.presence || font_family
    end
  end

  def self.current
    return Fallback.new(**DEFAULTS) unless table_exists?

    Rails.cache.fetch(CACHE_KEY, expires_in: CACHE_TTL) do
      first_or_create!
    end
  end

  # The values a new theme starts with and Reset to Defaults goes back to: the table's column
  # defaults, so a fork that changes those in a migration changes both, and DEFAULTS before
  # the table exists.
  def self.defaults
    return DEFAULTS unless table_exists?

    DEFAULTS.merge(column_defaults.symbolize_keys.slice(*DEFAULTS.keys))
  end

  def self.bust_cache!
    Rails.cache.delete(CACHE_KEY)
  end

  # Offered by the Theme page (main and accent font) and the admin app. A saved value that isn't
  # one of these stays valid and is offered as it is.
  FONT_PRESETS = [
    'Inter, system-ui, sans-serif',
    'Plus Jakarta Sans, system-ui, sans-serif',
    'DM Sans, system-ui, sans-serif',
    'Geist, system-ui, sans-serif',
    'Space Grotesk, system-ui, sans-serif',
    'Barlow, system-ui, sans-serif',
    'Michroma, sans-serif',
    'Orbitron, sans-serif',
    'IBM Plex Mono, ui-monospace, monospace',
    'Press Start 2P, monospace',
    'system-ui, -apple-system, sans-serif'
  ].freeze

  # Google Fonts families and the weights they have among those the admin uses (400 to 700).
  # The css2 API answers 400 when none of the requested weights exists, so a family missing
  # here is requested without weights, which loads its regular face.
  GOOGLE_FONT_WEIGHTS = {
    'Inter' => [400, 500, 600, 700],
    'Plus Jakarta Sans' => [400, 500, 600, 700],
    'DM Sans' => [400, 500, 600, 700],
    'Geist' => [400, 500, 600, 700],
    'Space Grotesk' => [400, 500, 600, 700],
    'Barlow' => [400, 500, 600, 700],
    'Michroma' => [400],
    'Orbitron' => [400, 500, 600, 700],
    'IBM Plex Mono' => [400, 500, 600, 700],
    'Press Start 2P' => [400]
  }.freeze

  # Installed on the device or built into CSS: never requested from Google Fonts.
  LOCAL_FONTS = [
    'serif', 'sans-serif', 'monospace', 'cursive', 'fantasy', 'math', 'emoji', 'fangsong',
    'system-ui', 'ui-serif', 'ui-sans-serif', 'ui-monospace', 'ui-rounded',
    '-apple-system', 'BlinkMacSystemFont', 'Segoe UI', 'Helvetica', 'Helvetica Neue', 'Arial',
    'Georgia', 'Times', 'Times New Roman', 'Courier', 'Courier New', 'Menlo', 'Monaco',
    'Consolas', 'SF Pro Text', 'SF Mono'
  ].map(&:downcase).freeze

  # Bitmap-style families, drawn very wide; the admin sets these a little smaller.
  PIXEL_FONTS = ['Press Start 2P'].freeze

  CSS_IDENTIFIER = /\A-?[a-zA-Z_][a-zA-Z0-9_-]*\z/.freeze

  # "'Press Start 2P', monospace" => ["Press Start 2P", "monospace"]
  def self.font_families(stack)
    stack.to_s.split(',').map { |name| name.strip.delete_prefix("'").delete_suffix("'").strip }.reject(&:empty?)
  end

  # The first family of a stack, the one the theme is choosing ("Michroma").
  def self.font_name(stack)
    font_families(stack).first
  end

  def self.local_font?(name)
    LOCAL_FONTS.include?(name.to_s.downcase)
  end

  def self.pixel_font?(stack)
    PIXEL_FONTS.include?(font_name(stack))
  end

  # The stack as a CSS value, or nil when it isn't one. A name that isn't a run of CSS identifiers
  # ("Press Start 2P": 2P starts with a digit) is quoted, or the browser drops the whole
  # declaration; other names are left as they are, which keeps keywords like sans-serif working.
  def self.css_font_stack(stack)
    return nil unless stack.to_s.match?(FONT_STACK_FORMAT)

    families = font_families(stack)
    return nil if families.empty?

    families.map do |name|
      name.split(/\s+/).all? { |word| word.match?(CSS_IDENTIFIER) } ? name : "'#{name}'"
    end.join(', ')
  end

  # The accent font, or the main font when none is chosen.
  def accent_font
    accent_font_family.presence || font_family
  end

  # SVG is deliberately excluded: Rails serves SVG blobs as attachments
  # (download), so an SVG logo/favicon would not render.
  ALLOWED_IMAGE_TYPES = %w[image/png image/jpeg image/webp image/x-icon].freeze
  MAX_LOGO_SIZE = 2.megabytes
  MAX_FAVICON_SIZE = 500.kilobytes

  # Custom CSS is rendered raw inside a <style> tag on every admin page, so
  # anything that could break out of the tag, run script, or load/send data
  # to another host is rejected.
  DANGEROUS_CSS_PATTERNS = [
    %r{</style}i,
    %r{<script}i,
    /</,
    />/,
    /\\/,
    /expression\s*\(/i,
    /@import/i,
    /javascript:/i,
    /image-set\s*\(/i
  ].freeze

  # url(...) values are only allowed when they point at a relative path on
  # this host or an inline data: image.
  CSS_URL_PATTERN = /url\s*\(\s*(['"]?)(.*?)\1\s*\)/im
  CSS_URL_OPENER = /url\s*\(/i
  SAFE_CSS_URL = %r{\A(?:data:image/[a-z0-9.+-]+[;,]|(?![a-z][a-z0-9+.-]*:)(?!//)[^\s'"()]*\z)}i

  def self.unsafe_css?(css)
    return false if css.blank?
    return true if DANGEROUS_CSS_PATTERNS.any? { |pattern| css.match?(pattern) }

    urls = css.scan(CSS_URL_PATTERN).map(&:last)
    return true if urls.size != css.scan(CSS_URL_OPENER).size

    urls.any? { |url| !url.strip.match?(SAFE_CSS_URL) }
  end

  private

  def acceptable_logo
    return unless logo.attached?
    errors.add(:logo, "must be an image") unless logo.blob.content_type.in?(ALLOWED_IMAGE_TYPES)
    errors.add(:logo, "must be less than 2MB") if logo.blob.byte_size > MAX_LOGO_SIZE
  end

  def acceptable_favicon
    return unless favicon.attached?
    errors.add(:favicon, "must be an image") unless favicon.blob.content_type.in?(ALLOWED_IMAGE_TYPES)
    errors.add(:favicon, "must be less than 500KB") if favicon.blob.byte_size > MAX_FAVICON_SIZE
  end

  def safe_custom_css
    return if custom_css.blank?
    if self.class.unsafe_css?(custom_css)
      errors.add(:custom_css, "contains potentially dangerous content")
    end
  end
end
