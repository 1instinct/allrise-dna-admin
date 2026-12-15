require 'test_helper'

class Spree::ProductAnswerTest < ActiveSupport::TestCase
  setup do
    @product = media_product(name: 'Wrap Top')
  end

  def answered_question
    question = Spree::ProductQuestion.create!(product: @product, user: create(:user), display_name: 'Jo K.',
                                              body: 'Is the fabric see-through in the white?', status: 'published')
    question.answers.create!(body: 'It is opaque', display_name: 'Staff', status: 'published', official: true)
    question.answers.create!(body: 'Mine is too', display_name: 'Sam P.', status: 'published')
    assert_equal 2, question.reload.answers_count
    question
  end

  test 'answers recount their question' do
    question = answered_question
    question.answers.first.update!(status: 'rejected')
    assert_equal 1, question.reload.answers_count
    question.answers.last.destroy!
    assert_equal 0, question.reload.answers_count
  end

  test 'destroying a question with answers, or its product, does not recount the deleted question' do
    question = answered_question
    question.destroy!
    refute Spree::ProductAnswer.exists?(question_id: question.id)

    other = answered_question
    @product.reload.destroy!
    refute Spree::ProductQuestion.exists?(other.id)
  end
end
