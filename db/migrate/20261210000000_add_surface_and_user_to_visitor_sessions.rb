# A visitor session belongs to a surface (web widget, site or app) and, once known, the signed-in user.
# Additive: a null surface reads as web, so there is no backfill.
class AddSurfaceAndUserToVisitorSessions < ActiveRecord::Migration[6.1]
  def change
    add_column :visitor_sessions, :surface, :string # web | site | app
    add_column :visitor_sessions, :platform, :string # ios | android | web
    add_column :visitor_sessions, :app_version, :string
    add_column :visitor_sessions, :user_id, :bigint # Spree user at the last ping

    add_index :visitor_sessions, %i[surface last_seen_at]
    add_index :visitor_sessions, %i[user_id last_seen_at]
    add_index :visitor_sessions, %i[contact_id surface last_seen_at], name: 'index_visitor_sessions_on_contact_surface_last_seen'
    add_foreign_key :visitor_sessions, :spree_users, column: :user_id, on_delete: :nullify, validate: false
  end
end
