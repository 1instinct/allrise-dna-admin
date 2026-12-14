module Visitors
  # The experiment variants a visitor has been assigned, from the spree_experiments gem when it is
  # installed (Spree::Assignment). This app does not require the gem, so everything here answers
  # empty when the constant is absent.
  module Experiments
    module_function

    # sessions: VisitorSessions (their contact's visitor token is the experiments anon id).
    # Returns { session_id => [{ key:, variant: }] } for sessions that have assignments, in two queries
    # at most: subject aliases for the tokens (when Spree::SubjectAlias exists), then the assignments.
    def variants_for(sessions)
      return {} unless defined?(Spree::Assignment)

      sessions = Array(sessions).compact
      tokens = sessions.to_h { |session| [session.id, session.contact&.visitor_token] }
      keys_by_token = subject_keys(tokens.values.compact.uniq)
      return {} if keys_by_token.empty?

      by_subject = Spree::Assignment.where(subject_key: keys_by_token.values.flatten.uniq).group_by(&:subject_key)
      sessions.each_with_object({}) do |session, result|
        keys = keys_by_token[tokens[session.id]] or next
        chips = keys.flat_map { |key| by_subject[key] || [] }.map { |a| { key: key_of(a).to_s, variant: variant_of(a).to_s } }.uniq
        result[session.id] = chips if chips.any?
      end
    end

    # { token => [subject keys] }: the token itself, plus what spree_subject_aliases maps it to.
    def subject_keys(tokens)
      keys = tokens.to_h { |token| [token, [token]] }
      if defined?(Spree::SubjectAlias)
        Spree::SubjectAlias.where(alias_key: tokens).pluck(:alias_key, :subject_key).each do |token, subject|
          keys[token] |= [subject]
        end
      end
      keys
    end

    def key_of(assignment)
      assignment.try(:experiment_key) || assignment.try(:experiment)&.try(:key)
    end

    def variant_of(assignment)
      assignment.try(:variant_key) || assignment.try(:variant)
    end
  end
end
