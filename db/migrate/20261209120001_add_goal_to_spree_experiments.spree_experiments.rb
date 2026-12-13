class AddGoalToSpreeExperiments < ActiveRecord::Migration[6.1]
  def change
    add_column :spree_experiments, :goal_event, :string
    add_column :spree_experiments, :goal_window_days, :integer, null: false, default: 7
  end
end
