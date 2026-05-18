require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module DnaAdmin
  class Application < Rails::Application
    config.to_prepare do
      # Load application's model / class decorators
      Dir.glob(File.join(File.dirname(__FILE__), "../app/**/*_decorator*.rb")) do |c|
        Rails.configuration.cache_classes ? require(c) : load(c)
      end

      # Load application's view overrides
      Dir.glob(File.join(File.dirname(__FILE__), "../app/overrides/*.rb")) do |c|
        Rails.configuration.cache_classes ? require(c) : load(c)
      end
    end

    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 5.2

    # spree_editor reads a DB preference during its initializer. Spree's
    # DB_EXCEPTIONS list for PostgreSQL omits ActiveRecord::ConnectionNotEstablished,
    # which is what the PG adapter raises on DNS failures (e.g. during Docker
    # builds where no database host exists). Fix it by adding the missing class
    # before spree_editor's initializer runs.
    initializer "allrise_dna_admin.fix_db_exceptions",
                before: "spree_editor.preferences" do
      Spree::Preferences::Store # force autoload so store.rb runs and defines DB_EXCEPTIONS
      if defined?(::DB_EXCEPTIONS)
        ::DB_EXCEPTIONS << ActiveRecord::ConnectionNotEstablished unless
          ::DB_EXCEPTIONS.include?(ActiveRecord::ConnectionNotEstablished)
      end
    rescue NameError
      nil
    end
  end
end
