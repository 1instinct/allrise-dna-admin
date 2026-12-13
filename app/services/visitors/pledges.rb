module Visitors
  # Crowdfunding pledges on the visitors pages, from the crowdfunding gem when it is installed
  # (Spree::Pledge, one per order). This app does not require the gem, so everything here answers
  # empty when the constant is absent.
  module Pledges
    module_function

    # orders: Spree::Orders. Returns { order_id => { campaign:, amount:, currency:, status: } }.
    def for(orders)
      return {} unless defined?(Spree::Pledge)

      ids = Array(orders).compact.map(&:id)
      return {} if ids.empty?

      Spree::Pledge.where(order_id: ids).each_with_object({}) { |pledge, result| result[pledge.order_id] = present(pledge) }
    end

    # A user's pledges, newest first (the visit page's Pledges panel): [{ order_number:, campaign:, ... }].
    def for_user(user)
      return [] unless defined?(Spree::Pledge) && user

      Spree::Pledge.where(order_id: Spree::Order.where(user_id: user.id).pluck(:id)).order(id: :desc).limit(20).map do |pledge|
        present(pledge).merge(order_number: pledge.try(:order)&.number)
      end
    end

    # { order_id => true } for carts holding a tier line (a variant answering pledge_tier?). Empty when
    # the gem is absent, so a cart is never badged as a pledge by guesswork.
    def pledge_carts(orders)
      return {} unless defined?(Spree::Pledge)

      Array(orders).compact.each_with_object({}) do |order, result|
        result[order.id] = true if order.line_items.any? { |line| line.variant.try(:pledge_tier?) }
      end
    end

    def present(pledge)
      order = pledge.try(:order)
      {
        campaign: (pledge.try(:campaign).try(:name) || pledge.try(:campaign)).to_s,
        amount: format('%.2f', pledge.amount.to_d),
        currency: (pledge.try(:currency) || order&.currency).to_s,
        status: (pledge.try(:status) || pledge.try(:state)).to_s
      }
    end
  end
end
