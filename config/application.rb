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

    # Spree editor tries to read DB preferences during initialization; rescue
    # gracefully so assets:precompile works without a live database connection.
    config.before_initialize do
      ActiveSupport.on_load(:active_record) {}
      if defined?(Spree::Preferences::Store)
        Spree::Preferences::Store.prepend(Module.new do
          def should_persist?
            super
          rescue => e
            false
          end
        end)
      end
    end
  end
end
