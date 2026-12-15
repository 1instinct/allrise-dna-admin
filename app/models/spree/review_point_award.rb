# Review points paid to a buyer for a product (Reviews::AwardPoints): at most one per buyer and
# product, kept when the review is deleted so a rewrite doesn't earn them again.
module Spree
  class ReviewPointAward < Spree::Base
    self.table_name = 'spree_review_point_awards'

    belongs_to :user, class_name: 'Spree::User'
    belongs_to :product, class_name: 'Spree::Product'
    belongs_to :review, class_name: 'Spree::Review', optional: true
  end
end
