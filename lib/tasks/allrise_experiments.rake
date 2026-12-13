namespace :allrise do
  desc 'Create the draft play_all_cases experiment if it does not exist (idempotent)'
  task seed_experiments: :environment do
    if Spree::Experiment.exists?(key: 'play_all_cases')
      puts 'allrise: play_all_cases already exists, nothing to do'
    else
      Spree::Experiment.create!(
        key: 'play_all_cases',
        name: 'Play all cases',
        hypothesis: 'Skipping category selection and serving all cases raises cases judged per user.',
        surface: 'app',
        status: 'draft',
        fallback_variant: 'control',
        goal_event: 'case_judged',
        goal_window_days: 7,
        variants: [
          Spree::ExperimentVariant.new(key: 'control', weight: 50, position: 0),
          Spree::ExperimentVariant.new(key: 'play_all', weight: 50, position: 1)
        ]
      )
      puts 'allrise: created draft experiment play_all_cases'
    end
  end
end
