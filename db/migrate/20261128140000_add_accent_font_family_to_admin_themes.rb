# The admin theme's accent font, for badges, counts, small headings, labels and meta lines.
# Blank (the default) means the main font_family, so existing themes look the same.
class AddAccentFontFamilyToAdminThemes < ActiveRecord::Migration[6.1]
  def change
    add_column :admin_themes, :accent_font_family, :string
  end
end
