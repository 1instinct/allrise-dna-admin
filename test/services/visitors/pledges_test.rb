require 'test_helper'

# Visitors::Pledges: pledges on orders, only where the crowdfunding gem exists.
class Visitors::PledgesTest < ActiveSupport::TestCase
  include ChatTestHelper
  include VisitorGemStubs

  setup do
    @user = create(:user)
    @order = completed_order(user: @user)
  end

  test 'it is empty, and nothing raises, when the crowdfunding gem is not installed' do
    assert_not defined?(Spree::Pledge)
    assert_equal({}, Visitors::Pledges.for([@order]))
    assert_equal [], Visitors::Pledges.for_user(@user)
    assert_equal({}, Visitors::Pledges.pledge_carts([chat_cart]))
  end

  test 'pledges by order id, and for a user' do
    pledge = fake_model(:order_id, :order, :campaign, :amount, :currency, :status)
    pledge.create(order_id: @order.id, order: @order, campaign: 'Big Film', amount: 25, currency: 'USD', status: 'pledged')

    with_stubbed_spree_constants(Pledge: pledge) do
      assert_equal({ @order.id => { campaign: 'Big Film', amount: '25.00', currency: 'USD', status: 'pledged' } },
                   Visitors::Pledges.for([@order, completed_order]))
      assert_equal({}, Visitors::Pledges.for([]))
      assert_equal [{ campaign: 'Big Film', amount: '25.00', currency: 'USD', status: 'pledged', order_number: @order.number }],
                   Visitors::Pledges.for_user(@user)
    end
  end

  test 'carts with a tier line are flagged, others are not' do
    tier = chat_cart
    plain = chat_cart
    line = tier.line_items.to_a.first
    line.variant.define_singleton_method(:pledge_tier?) { true }

    with_stubbed_spree_constants(Pledge: fake_model(:order_id)) do
      assert_equal({ tier.id => true }, Visitors::Pledges.pledge_carts([tier, plain]))
    end
  end
end
