require 'test_helper'
require 'minitest/mock'

class Spree::Admin::ThemeControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include Spree::Core::Engine.routes.url_helpers

  setup do
    AdminTheme.delete_all
    Rails.cache.clear
    @admin = Spree.user_class.create!(email: "theme-admin-#{SecureRandom.hex(4)}@example.com", password: 'password123')
    @admin.spree_roles << Spree::Role.find_or_create_by!(name: 'admin')
    sign_in @admin, scope: :spree_user
  end

  test "GET show renders theme editor" do
    get admin_theme_path
    assert_response :ok
  end

  test "GET show creates default theme if none exists" do
    assert_equal 0, AdminTheme.count
    get admin_theme_path
    assert_equal 1, AdminTheme.count
  end

  test "PUT update saves theme and busts cache" do
    AdminTheme.current
    put admin_theme_path, params: {
      admin_theme: { primary_color: '#ff0000', brand_name: 'My Brand' }
    }
    assert_redirected_to admin_theme_path
    theme = AdminTheme.first
    assert_equal '#ff0000', theme.primary_color
    assert_equal 'My Brand', theme.brand_name
  end

  test "PUT update with invalid data re-renders form" do
    AdminTheme.current
    put admin_theme_path, params: {
      admin_theme: { primary_color: 'not-hex' }
    }
    assert_response :ok
  end

  test "PUT update with logo upload" do
    AdminTheme.current
    file = fixture_file_upload("test/fixtures/files/test-image.png", "image/png")
    put admin_theme_path, params: { admin_theme: { logo: file } }
    assert_redirected_to admin_theme_path
    assert AdminTheme.first.logo.attached?
  end

  test "GET show renders with logo and favicon attached" do
    theme = AdminTheme.current
    theme.logo.attach(fixture_file_upload("test/fixtures/files/test-image.png", "image/png"))
    theme.favicon.attach(fixture_file_upload("test/fixtures/files/test-image.png", "image/png"))
    theme.save!
    AdminTheme.bust_cache!

    get admin_theme_path
    assert_response :ok
    assert_select "input[type=checkbox][name='admin_theme[remove_logo]']"
    assert_select "input[type=checkbox][name='admin_theme[remove_favicon]']"
    assert_select "img.admin-logo"
  end

  test "PUT update with remove_logo purges the logo" do
    theme = AdminTheme.current
    theme.logo.attach(fixture_file_upload("test/fixtures/files/test-image.png", "image/png"))
    theme.save!

    put admin_theme_path, params: { admin_theme: { brand_name: 'Kept', remove_logo: '1' } }
    assert_redirected_to admin_theme_path
    assert_not AdminTheme.first.logo.attached?
  end

  test "PUT update saves the main and accent fonts" do
    AdminTheme.current
    put admin_theme_path, params: {
      admin_theme: { font_family: 'Michroma, sans-serif', accent_font_family: 'Press Start 2P, monospace' }
    }
    assert_redirected_to admin_theme_path
    theme = AdminTheme.first
    assert_equal 'Michroma, sans-serif', theme.font_family
    assert_equal 'Press Start 2P, monospace', theme.accent_font_family

    put admin_theme_path, params: { admin_theme: { accent_font_family: '' } }
    assert_redirected_to admin_theme_path
    assert_equal '', AdminTheme.first.accent_font_family.to_s
    assert_equal 'Michroma, sans-serif', AdminTheme.first.accent_font
  end

  test "PUT update refuses an accent font that isn't a font stack" do
    saved = AdminTheme.current.accent_font_family
    put admin_theme_path, params: { admin_theme: { accent_font_family: "Inter; } body { display:none" } }
    assert_response :ok
    assert_equal saved, AdminTheme.first.accent_font_family
  end

  test "PUT update clears the cached theme, so the next page shows the new fonts" do
    AdminTheme.current
    get admin_theme_path
    assert Rails.cache.exist?(AdminTheme::CACHE_KEY), 'rendering the admin caches the theme'

    put admin_theme_path, params: { admin_theme: { font_family: 'Michroma, sans-serif', accent_font_family: 'Orbitron, sans-serif' } }
    assert_nil Rails.cache.read(AdminTheme::CACHE_KEY)

    get admin_theme_path
    assert_includes response.body, '--admin-font: Michroma, sans-serif;'
    assert_includes response.body, '--admin-accent-font: Orbitron, sans-serif;'
  end

  test "the theme variables give both fonts, quoted for CSS, and load each one" do
    AdminTheme.current.update!(font_family: 'Michroma, sans-serif', accent_font_family: 'Press Start 2P, monospace')
    get admin_theme_path
    assert_includes response.body, '--admin-font: Michroma, sans-serif;'
    assert_includes response.body, "--admin-accent-font: 'Press Start 2P', monospace;"
    assert_not_includes response.body, '&#39;Press Start 2P&#39;, monospace;'
    assert_select 'link[rel=stylesheet][href="https://fonts.googleapis.com/css2?family=Michroma&display=swap"]'
    assert_select 'link[rel=stylesheet][href="https://fonts.googleapis.com/css2?family=Press+Start+2P&display=swap"]'
    assert_includes response.body, "setAttribute('data-accent-font', 'pixel')"
  end

  test "the theme variables use the main font as the accent font when none is chosen" do
    AdminTheme.current.update!(font_family: 'Inter, system-ui, sans-serif', accent_font_family: nil)
    get admin_theme_path
    assert_includes response.body, '--admin-font: Inter, system-ui, sans-serif;'
    assert_includes response.body, '--admin-accent-font: Inter, system-ui, sans-serif;'
    assert_select 'link[href*="fonts.googleapis.com/css2"]', 1
    assert_not_includes response.body, "data-accent-font"
  end

  test "GET show offers both font selects and keeps a saved font that isn't a preset" do
    AdminTheme.current.update!(font_family: "'Helvetica Neue', Arial, sans-serif", accent_font_family: 'Michroma, sans-serif')
    get admin_theme_path
    assert_select 'select#admin_theme_font_family option[selected]', text: 'Helvetica Neue'
    assert_select 'select#admin_theme_accent_font_family option[selected]', text: 'Michroma'
    assert_select 'select#admin_theme_accent_font_family option[value=""]'
    assert_select 'select#admin_theme_accent_font_family option[value="Press Start 2P, monospace"][data-font-kind=pixel]'
  end

  test "Reset to Defaults goes back to the table's defaults, the accent font included" do
    get admin_theme_path
    reset = css_select('a[data-method=put]').find { |a| a['href'].include?('admin_theme') }
    assert reset, 'the reset link is shown'
    query = Rack::Utils.parse_nested_query(URI.parse(reset['href']).query)['admin_theme']
    assert_equal AdminTheme.column_defaults['font_family'], query['font_family']
    assert_equal AdminTheme.column_defaults['accent_font_family'].to_s, query['accent_font_family']
    assert_equal AdminTheme.column_defaults['primary_color'], query['primary_color']
  end

  test "admin pages render with default theme when admin_themes table is missing" do
    AdminTheme.stub(:table_exists?, false) do
      get admin_homepage_sections_path
    end
    assert_response :ok
    assert_includes response.body, "--admin-primary: #6366f1"
  end
end
