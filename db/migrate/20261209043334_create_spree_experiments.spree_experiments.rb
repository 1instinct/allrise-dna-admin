# This migration comes from spree_experiments (originally 20261208000000)
class CreateSpreeExperiments < ActiveRecord::Migration[6.1]
  def change
    create_table :spree_audiences do |t|
      t.string :name, null: false
      t.jsonb :rules, null: false, default: []
      t.timestamps
    end

    create_table :spree_experiments do |t|
      t.string :key, null: false
      t.string :name, null: false
      t.text :hypothesis
      t.string :surface, null: false, default: 'both'
      t.string :status, null: false, default: 'draft'
      t.references :audience, index: true
      t.string :fallback_variant, null: false, default: 'control'
      t.timestamps
    end
    add_index :spree_experiments, :key, unique: true

    create_table :spree_experiment_variants do |t|
      t.references :experiment, null: false, index: true
      t.string :key, null: false
      t.integer :weight, null: false, default: 0
      t.integer :position, null: false, default: 0
      t.timestamps
    end
    add_index :spree_experiment_variants, %i[experiment_id key], unique: true

    create_table :spree_assignments do |t|
      t.references :experiment, null: false, index: false
      t.string :subject_key, null: false
      t.string :variant_key, null: false
      t.timestamps
    end
    add_index :spree_assignments, %i[experiment_id subject_key], unique: true
    add_index :spree_assignments, :subject_key

    create_table :spree_subject_aliases do |t|
      t.string :anon_id, null: false
      t.string :subject_key, null: false
      t.bigint :user_id
      t.timestamps
    end
    add_index :spree_subject_aliases, :anon_id, unique: true
    add_index :spree_subject_aliases, :subject_key
    add_index :spree_subject_aliases, :user_id

    create_table :spree_subject_tags do |t|
      t.string :subject_key, null: false
      t.string :tag, null: false
      t.timestamps
    end
    add_index :spree_subject_tags, %i[subject_key tag], unique: true

    create_table :spree_experiment_events do |t|
      t.references :experiment, index: true
      t.string :subject_key, null: false
      t.string :name, null: false
      t.jsonb :properties, null: false, default: {}
      t.datetime :occurred_at, null: false
      t.timestamps
    end
    add_index :spree_experiment_events, %i[subject_key occurred_at]
    add_index :spree_experiment_events, %i[experiment_id name]
  end
end
