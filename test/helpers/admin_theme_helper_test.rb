require 'test_helper'

class AdminThemeHelperTest < ActionView::TestCase
  include AdminThemeHelper

  test 'theme_font_url asks a multi-weight family for the weights it has' do
    assert_equal 'https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap',
                 theme_font_url('Inter, system-ui, sans-serif')
    assert_equal 'https://fonts.googleapis.com/css2?family=IBM+Plex+Mono:wght@400;500;600;700&display=swap',
                 theme_font_url('IBM Plex Mono, ui-monospace, monospace')
  end

  test 'theme_font_url asks a single-weight family for no weights, which css2 would refuse' do
    assert_equal 'https://fonts.googleapis.com/css2?family=Michroma&display=swap', theme_font_url('Michroma, sans-serif')
    assert_equal 'https://fonts.googleapis.com/css2?family=Press+Start+2P&display=swap',
                 theme_font_url('Press Start 2P, monospace')
  end

  test 'theme_font_url strips quotes and asks an unlisted family for its regular face' do
    assert_equal 'https://fonts.googleapis.com/css2?family=Press+Start+2P&display=swap',
                 theme_font_url("'Press Start 2P', monospace")
    assert_equal 'https://fonts.googleapis.com/css2?family=Lobster+Two&display=swap', theme_font_url("'Lobster Two', cursive")
  end

  test 'theme_font_url requests nothing for system fonts, blanks or invalid stacks' do
    ['system-ui, -apple-system, sans-serif', 'sans-serif', '-apple-system, BlinkMacSystemFont, sans-serif',
     "'Helvetica Neue', Arial, sans-serif", 'Georgia, serif', '', nil, "Inter; } body { color: red"].each do |stack|
      assert_nil theme_font_url(stack), "#{stack.inspect} should not be requested"
    end
  end

  test 'theme_font_urls loads the main and accent fonts once each' do
    theme = AdminTheme.new(font_family: 'Michroma, sans-serif', accent_font_family: 'Press Start 2P, monospace')
    assert_equal %w[Michroma Press+Start+2P], theme_font_urls(theme).map { |url| url[/family=([^:&]+)/, 1] }

    theme.accent_font_family = ''
    assert_equal ['https://fonts.googleapis.com/css2?family=Michroma&display=swap'], theme_font_urls(theme)

    theme.font_family = 'system-ui, sans-serif'
    assert_empty theme_font_urls(theme)
  end

  test 'theme_font_stack quotes names CSS needs quoted and is safe to write into a style tag' do
    stack = theme_font_stack('Press Start 2P, monospace')
    assert_equal "'Press Start 2P', monospace", stack
    assert stack.html_safe?
    assert_equal 'Inter, system-ui, sans-serif', theme_font_stack('Inter, system-ui, sans-serif')
    # Quotes a name doesn't need are dropped; both forms are the same to CSS.
    assert_equal 'Inter, Helvetica Neue, sans-serif', theme_font_stack("Inter, 'Helvetica Neue', sans-serif")
    assert_equal 'system-ui, -apple-system, sans-serif', theme_font_stack('system-ui, -apple-system, sans-serif')
  end

  test 'theme_font_stack gives the default stack for a value that is not a font stack' do
    ["Inter; } body { display:none", "'Unclosed, sans-serif", "</style><script>", ''].each do |value|
      assert_equal 'Inter, system-ui, sans-serif', theme_font_stack(value)
    end
  end

  test 'theme_accent_font_kind marks pixel fonts' do
    assert_equal 'pixel', theme_accent_font_kind(AdminTheme.new(font_family: 'Inter', accent_font_family: 'Press Start 2P, monospace'))
    assert_equal 'pixel', theme_accent_font_kind(AdminTheme.new(font_family: 'Press Start 2P, monospace', accent_font_family: nil))
    assert_nil theme_accent_font_kind(AdminTheme.new(font_family: 'Inter', accent_font_family: 'Michroma, sans-serif'))
  end

  test 'theme_font_options offers the presets with what the preview needs' do
    options = option_nodes(theme_font_options('Michroma, sans-serif'))
    assert_equal AdminTheme::FONT_PRESETS, options.map { |o| o['value'] }

    michroma = options.find { |o| o['value'] == 'Michroma, sans-serif' }
    assert_equal 'selected', michroma['selected']
    assert_equal 'Michroma', michroma.text
    assert_equal 'https://fonts.googleapis.com/css2?family=Michroma&display=swap', michroma['data-font-url']
    assert_equal 'Michroma, sans-serif', michroma['data-font-stack']

    pixel = options.find { |o| o['value'] == 'Press Start 2P, monospace' }
    assert_equal "'Press Start 2P', monospace", pixel['data-font-stack']
    assert_equal 'pixel', pixel['data-font-kind']
    assert_nil options.find { |o| o['value'].start_with?('system-ui') }['data-font-url']
  end

  test 'theme_font_options keeps a saved value that is not a preset, so saving the page keeps it' do
    options = option_nodes(theme_font_options("'Helvetica Neue', Arial, sans-serif"))
    selected = options.select { |o| o['selected'] }
    assert_equal ["'Helvetica Neue', Arial, sans-serif"], selected.map { |o| o['value'] }
    assert_equal 'Helvetica Neue', selected.first.text
    assert_equal AdminTheme::FONT_PRESETS.size + 1, options.size
  end

  test 'theme_font_options with a blank option selects it for a blank value' do
    first = option_nodes(theme_font_options(nil, blank: 'Same as the main font')).first
    assert_equal ['', 'selected', 'Same as the main font'], [first['value'], first['selected'], first.text]
  end

  private

  def option_nodes(html)
    Nokogiri::HTML.fragment(html).css('option')
  end
end
