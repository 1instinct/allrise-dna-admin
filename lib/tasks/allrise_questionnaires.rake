namespace :allrise do
  # AllRise content for the generic spree_questionnaires engine. The gem owns the models,
  # API and admin; this task only creates the court-intake questionnaire as a draft, so an
  # admin reviews it under Questionnaires and activates it there.
  ALLRISE_COURT_INTAKE = {
    key: 'court_intake',
    name: 'Court intake',
    surface: 'app',
    reward: {
      'kind' => 'confetti',
      'title' => 'Court is in session!',
      'message' => 'Your docket is ready, Your Honor. Your first challenges are waiting.',
      'haptic' => true,
      'duration_ms' => 2500
    },
    questions: [
      {
        prompt: 'What brings you to court today?',
        kind: 'single',
        options: [
          ['drama', 'I live for a juicy scandal', %w[motive_drama]],
          ['justice', 'Testing my sense of justice', %w[motive_justice]],
          ['study', 'Law school (or law school dreams)', %w[motive_study]],
          ['casual', 'Just killing time', %w[motive_casual]]
        ]
      },
      {
        prompt: 'Which cases belong on your docket? Pick as many as you like.',
        kind: 'multi',
        options: [
          ['celebrity', 'Celebrity showdowns', %w[likes_celebrity]],
          ['business', 'Corporate cage matches', %w[likes_business]],
          ['injury', 'Slips, trips and injuries', %w[likes_injury]],
          ['consumer', 'Consumer vs. big brand', %w[likes_consumer]],
          ['bizarre', 'The truly bizarre', %w[likes_bizarre]]
        ]
      },
      {
        prompt: 'How do you rule?',
        kind: 'single',
        options: [
          ['gut', 'Gut instinct, gavel down', %w[style_gut]],
          ['details', 'I read every word', %w[style_details]],
          ['money', 'Follow the money', %w[style_money]],
          ['underdog', 'Side with the underdog', %w[style_underdog]]
        ]
      },
      {
        prompt: 'How often will court be in session?',
        kind: 'single',
        options: [
          ['daily', 'Every day', %w[cadence_daily]],
          ['weekly', 'A few times a week', %w[cadence_weekly]],
          ['weekends', 'Weekends only', %w[cadence_weekends]]
        ]
      }
    ]
  }.freeze

  desc 'Create the draft court_intake questionnaire if it does not exist (idempotent)'
  task seed_questionnaires: :environment do
    if Spree::Questionnaire.exists?(key: ALLRISE_COURT_INTAKE[:key])
      puts "allrise: #{ALLRISE_COURT_INTAKE[:key]} already exists, nothing to do"
      next
    end

    questionnaire = Spree::Questionnaire.new(
      ALLRISE_COURT_INTAKE.slice(:key, :name, :surface, :reward).merge(status: 'draft')
    )
    ALLRISE_COURT_INTAKE[:questions].each_with_index do |question, index|
      record = questionnaire.questions.build(prompt: question[:prompt], kind: question[:kind], position: index)
      question[:options].each_with_index do |(key, label, tags), position|
        record.options.build(key: key, label: label, tags: tags, position: position)
      end
    end
    questionnaire.save!
    puts "allrise: created draft questionnaire #{ALLRISE_COURT_INTAKE[:key]} with #{questionnaire.questions.size} questions"
  end
end
