# One row per buyer and product that has been paid review points (Reviews::AwardPoints). It
# outlives the review, so deleting a review and writing it again doesn't pay a second time.
# Backfilled from reviews already paid.
class CreateSpreeReviewPointAwards < ActiveRecord::Migration[6.1]
  def up
    create_table :spree_review_point_awards do |t|
      t.references :user, type: :integer, null: false, index: false,
                          foreign_key: { to_table: :spree_users, on_delete: :cascade }
      t.references :product, type: :integer, null: false, index: true,
                             foreign_key: { to_table: :spree_products, on_delete: :cascade }
      # The review that earned them; nulled when the customer deletes it.
      t.references :review, index: true, foreign_key: { to_table: :spree_reviews, on_delete: :nullify }
      t.integer :points, null: false, default: 0
      t.datetime :awarded_at, null: false
      t.timestamps
    end
    add_index :spree_review_point_awards, %i[user_id product_id], unique: true,
                                                                  name: 'index_spree_review_point_awards_unique'

    execute <<~SQL
      INSERT INTO spree_review_point_awards (user_id, product_id, review_id, points, awarded_at, created_at, updated_at)
      SELECT r.user_id, r.reviewable_id, r.id,
             COALESCE((SELECT SUM(t.loyalty_points) FROM spree_loyalty_points_transactions t
                       WHERE t.source_type = 'Spree::Review' AND t.source_id = r.id
                         AND t.type = 'Spree::LoyaltyPointsCreditTransaction'), 0),
             r.points_awarded_at, NOW(), NOW()
      FROM spree_reviews r
      JOIN spree_users u ON u.id = r.user_id
      JOIN spree_products p ON p.id = r.reviewable_id
      WHERE r.reviewable_type = 'Spree::Product' AND r.points_awarded_at IS NOT NULL
      ON CONFLICT DO NOTHING
    SQL
  end

  def down
    drop_table :spree_review_point_awards
  end
end
