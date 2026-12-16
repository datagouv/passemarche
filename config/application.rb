# frozen_string_literal: true

require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module VoieRapide
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.0

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    config.time_zone = 'Europe/Paris'
    config.active_record.yaml_column_permitted_classes = [Symbol, Time]
    # config.eager_load_paths << Rails.root.join("extras")

    # I18n configuration
    config.i18n.default_locale = :fr
    config.i18n.available_locales = %i[fr en]

    # Use cache-backed sessions to avoid the 4KB cookie size limit
    config.session_store :cache_store

    # Configure Active Job to use SolidQueue
    config.active_job.queue_adapter = :solid_queue
    config.solid_queue.connects_to = { database: { writing: :queue } }

    # Configure Mission Control Jobs
    config.mission_control.jobs.base_controller_class = 'Admin::ApplicationController'
    config.mission_control.jobs.http_basic_auth_enabled = false

    # Configure ViewComponent preview paths for Lookbook, mounted in development,
    # test and sandbox (config/routes.rb) — shared here so all of them pick it up.
    preview_paths = [
      Rails.root.join('test/components/previews').to_s,
      Rails.root.join('spec/components/previews').to_s
    ]
    config.view_component.previews.paths = preview_paths
    config.view_component.previews.controller = 'ComponentPreviewsController'

    # Lookbook resolves preview classes with `constantize`, which relies on Zeitwerk
    # autoloading — these paths aren't under app/ so they're invisible to it otherwise,
    # causing every preview to silently fail to load (Lookbook rescues the NameError).
    config.autoload_paths += preview_paths
  end
end
