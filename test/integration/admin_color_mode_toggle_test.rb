require 'test_helper'

# The header's colour-mode toggle (_color_mode_toggle.html.erb, color_mode_toggle.js) and the
# head script that applies a saved choice before the page draws (_theme_variables.html.erb).
class AdminColorModeToggleTest < ActionDispatch::IntegrationTest
  include Warden::Test::Helpers

  setup do
    Rails.cache.clear
    admin = create(:user)
    admin.spree_roles << Spree::Role.find_or_create_by!(name: 'admin')
    login_as(admin, scope: :spree_user)
  end

  teardown { Warden.test_reset! }

  test 'every admin page has the toggle next to the account menu' do
    get '/admin/orders'

    assert_response :success
    assert_select 'header.header button#colorModeToggle[aria-label]' do
      assert_select 'svg.color-mode-icon-system'
      assert_select 'svg.color-mode-icon-light'
      assert_select 'svg.color-mode-icon-dark'
    end
  end

  test "the head script prefers this browser's saved choice over the site default" do
    get '/admin/orders'

    head = css_select('head script').map(&:text).join("\n")
    assert_includes head, "localStorage.getItem('dnaAdminColorMode')"
    assert_includes head, "setAttribute('data-color-mode'"
  end

  test "the theme's colour mode is still the default" do
    AdminTheme.current.update!(color_mode: 'dark')
    AdminTheme.bust_cache!

    get '/admin/orders'

    assert_includes response.body, "var mode = 'dark';"
  end
end
