namespace :allrise do
  desc 'Create the draft legal_professional questionnaire if it does not exist (idempotent)'
  task seed_questionnaires: :environment do
    if Spree::Questionnaire.exists?(key: 'legal_professional')
      puts 'allrise: legal_professional already exists, nothing to do'
    else
      Spree::Questionnaire.create!(
        key: 'legal_professional',
        name: 'Legal professional?',
        status: 'draft',
        surface: 'app',
        reward: {
          'kind' => 'confetti',
          'title' => 'Thank you!',
          'message' => 'Your answer helps us tailor AllRise to you.',
          'haptic' => true,
          'duration_ms' => 3000
        },
        questions_attributes: [
          {
            prompt: 'Are you a legal professional?',
            kind: 'single',
            position: 0,
            options_attributes: [
              { key: 'yes', label: 'Yes', position: 0, tags: ['legal_professional'] },
              { key: 'no', label: 'No', position: 1, tags: ['not_legal_professional'] }
            ]
          }
        ]
      )
      puts 'allrise: created draft questionnaire legal_professional'
    end
  end
end
