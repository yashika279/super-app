require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module SuperApp
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Every tenant gets "<slug>.<store_base_domain>" as its first domain.
    # "localhost" subdomains resolve to this machine, so they work in
    # development without DNS; set STORE_BASE_DOMAIN in production.
    config.x.store_base_domain = ENV["STORE_BASE_DOMAIN"].presence || "localhost"

    # Show times to staff in India time (stored as UTC in the database).
    config.time_zone = "Asia/Kolkata"

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
