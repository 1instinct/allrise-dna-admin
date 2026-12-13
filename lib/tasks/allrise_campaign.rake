namespace :allrise do
  desc 'Create the draft card-box campaign with PLACEHOLDER values if it does not exist (idempotent by slug)'
  task seed_campaign: :environment do
    if Spree::Campaign.exists?(slug: 'card-box')
      puts 'allrise: campaign card-box already exists, nothing to do'
    else
      # Every name, price, goal and limit below is a PLACEHOLDER for the owner to replace in
      # the admin (Crowdfunding). The deadline, Terms URL and fine print are deliberately left
      # empty, so the campaign cannot be launched until they are filled in, and the tier
      # products are not yet available in the store (the owner makes them available first).
      Spree::Campaign.transaction do
        campaign = Spree::Campaign.create!(
          slug: 'card-box',
          name: 'PLACEHOLDER: card box preorder',
          summary: 'PLACEHOLDER summary. Replace before launch.',
          story: 'PLACEHOLDER story. Replace before launch.',
          goal_amount: 1000, # PLACEHOLDER goal, set the real one in the admin
          currency: 'USD',
          status: 'draft',
          reward_tiers_attributes: [
            { title: 'PLACEHOLDER tier A', description: 'PLACEHOLDER', new_price: 10, position: 0 },
            { title: 'PLACEHOLDER tier B', description: 'PLACEHOLDER', new_price: 25, limit: 100, position: 1 },
            { title: 'PLACEHOLDER tier C', description: 'PLACEHOLDER', new_price: 50, limit: 50, position: 2 }
          ]
        )
        campaign.reward_tiers.each { |tier| tier.variant.product.update!(available_on: nil) }
      end
      puts 'allrise: created draft campaign card-box with 3 PLACEHOLDER tiers. ' \
           'Before launching set the goal, deadline, Terms URL, fine print and tier details in the admin, ' \
           'and make the tier products available.'
    end
  end
end
