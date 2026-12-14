require 'test_helper'

# Visitors::Experiments: assignments for a page of sessions, only where spree_experiments exists.
class Visitors::ExperimentsTest < ActiveSupport::TestCase
  include ChatTestHelper
  include VisitorGemStubs

  setup do
    @contact = chat_contact
    @session = Visitors::Tracker.new(@contact).ping(url: '/')
  end

  test 'it is empty, and nothing raises, when spree_experiments is not installed' do
    assert_not defined?(Spree::Assignment)
    assert_equal({}, Visitors::Experiments.variants_for([@session]))
    assert_equal({}, Visitors::Experiments.variants_for([]))
  end

  test 'variants by session id, from the contact token' do
    assignment = fake_model(:subject_key, :experiment_key, :variant_key)
    assignment.create(subject_key: @contact.visitor_token, experiment_key: 'hero', variant_key: 'b')
    assignment.create(subject_key: @contact.visitor_token, experiment_key: 'price', variant_key: 'a')
    assignment.create(subject_key: 'someone-else', experiment_key: 'hero', variant_key: 'a')
    other = Visitors::Tracker.new(chat_contact(visitor_token: Contact.generate_visitor_token)).ping(url: '/x')

    with_stubbed_spree_constants(Assignment: assignment) do
      assert_equal({ @session.id => [{ key: 'hero', variant: 'b' }, { key: 'price', variant: 'a' }] },
                   Visitors::Experiments.variants_for([@session, other]))
    end
  end

  test 'a subject alias widens the keys: the user key carries assignments too' do
    assignment = fake_model(:subject_key, :experiment_key, :variant_key)
    alias_model = Class.new
    token = @contact.visitor_token
    alias_model.define_singleton_method(:where) do |_conditions|
      Object.new.tap { |rows| rows.define_singleton_method(:pluck) { |*| [[token, 'user:7']] } }
    end
    assignment.create(subject_key: 'user:7', experiment_key: 'hero', variant_key: 'c')

    with_stubbed_spree_constants(Assignment: assignment, SubjectAlias: alias_model) do
      assert_equal({ @session.id => [{ key: 'hero', variant: 'c' }] }, Visitors::Experiments.variants_for([@session]))
    end
  end
end
