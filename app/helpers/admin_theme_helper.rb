module AdminThemeHelper
  GOOGLE_FONTS_CSS = 'https://fonts.googleapis.com/css2'.freeze

  # Returns the custom CSS marked html_safe for output inside a <style> tag,
  # or an empty string if it fails the model's guard (which rejects any "<",
  # so "</style" can never appear in the output).
  def sanitize_css(css)
    return '' if css.blank? || AdminTheme.unsafe_css?(css)
    css.html_safe
  end

  # The Google Fonts stylesheet for a stack's first family, or nil for a font the device already
  # has. Weights are asked for only where AdminTheme::GOOGLE_FONT_WEIGHTS lists them: css2 answers
  # 400 when a family has none of the requested weights, and a single-weight family such as
  # Michroma needs none.
  def theme_font_url(font_family)
    name = AdminTheme.font_name(font_family)
    return nil if name.blank? || name.start_with?('system') || AdminTheme.local_font?(name)
    return nil unless AdminTheme.css_font_stack(font_family)

    family = ERB::Util.url_encode(name).gsub('%20', '+')
    weights = AdminTheme::GOOGLE_FONT_WEIGHTS[name]
    family += ":wght@#{weights.join(';')}" if weights && weights != [400]
    "#{GOOGLE_FONTS_CSS}?family=#{family}&display=swap"
  end

  # One stylesheet per font the theme uses (main and accent), so a family Google doesn't serve
  # can't stop the other from loading.
  def theme_font_urls(theme)
    [theme.font_family, theme.accent_font].map { |stack| theme_font_url(stack) }.compact.uniq
  end

  # A font stack ready to write into the admin's <style> tag. ERB would escape its quotes to
  # &#39;, which a <style> tag does not decode, so it is returned html_safe; AdminTheme's format
  # check (names, single quotes and commas only) is what makes that safe. A stored value that
  # fails it gives the default stack.
  def theme_font_stack(font_family)
    (AdminTheme.css_font_stack(font_family) || AdminTheme.css_font_stack(AdminTheme::DEFAULTS[:font_family])).html_safe
  end

  # 'pixel' for a bitmap-style accent font (set a little smaller by dna-modern.css), else nil.
  def theme_accent_font_kind(theme)
    'pixel' if AdminTheme.pixel_font?(theme.accent_font)
  end

  # Options for a font select: the presets, plus the saved value when it isn't one, so saving
  # the page never swaps it for the first preset. Each option carries what the live preview
  # needs: the stylesheet, the CSS stack and whether it is a pixel font.
  def theme_font_options(selected, blank: nil)
    stacks = AdminTheme::FONT_PRESETS.dup
    stacks << selected if selected.present? && !stacks.include?(selected) && AdminTheme.css_font_stack(selected)
    options = stacks.map do |stack|
      data = { font_url: theme_font_url(stack), font_stack: AdminTheme.css_font_stack(stack),
               font_kind: ('pixel' if AdminTheme.pixel_font?(stack)) }
      [AdminTheme.font_name(stack), stack, { data: data }]
    end
    options.unshift([blank, '', { data: { font_url: nil, font_stack: nil } }]) if blank
    options_for_select(options, selected.to_s)
  end
end
