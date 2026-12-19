# This migration comes from spree_questionnaires (originally 20261209100000)
class CreateSpreeQuestionnaires < ActiveRecord::Migration[6.1]
  def change
    create_table :spree_questionnaires do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.string :status, null: false, default: 'draft'
      t.string :surface, null: false, default: 'both'
      t.bigint :audience_id
      t.integer :position, null: false, default: 0
      t.jsonb :reward, null: false, default: {}
      t.timestamps
    end
    add_index :spree_questionnaires, :key, unique: true
    add_index :spree_questionnaires, :audience_id
    add_index :spree_questionnaires, %i[status position]

    create_table :spree_questions do |t|
      t.references :questionnaire, null: false, index: true
      t.string :prompt, null: false
      t.string :kind, null: false, default: 'single'
      t.integer :position, null: false, default: 0
      t.timestamps
    end

    create_table :spree_question_options do |t|
      t.references :question, null: false, index: false
      t.string :key, null: false
      t.string :label, null: false
      t.integer :position, null: false, default: 0
      t.jsonb :tags, null: false, default: []
      t.timestamps
    end
    add_index :spree_question_options, %i[question_id key], unique: true

    create_table :spree_question_answers do |t|
      t.references :questionnaire, null: false, index: true
      t.references :question, null: false, index: false
      t.string :subject_key, null: false
      t.jsonb :option_keys, null: false, default: []
      t.datetime :answered_at, null: false
      t.timestamps
    end
    add_index :spree_question_answers, %i[question_id subject_key], unique: true
    add_index :spree_question_answers, :subject_key
  end
end
