# frozen_string_literal: true

require 'capybara/selenium/driver'

if Gem::Version.new(Capybara::VERSION) > Gem::Version.new('3.40.0')
  raise "Capybara #{Capybara::VERSION} : vérifier si teamcapybara/capybara#2865 est corrigé " \
        'et supprimer features/support/capybara_chrome_reset.rb'
end

module CapybaraChromeWildcardOriginReset
  private

  def execute_cdp(cmd, params = {})
    return super unless cmd == 'Storage.clearDataForOrigin' && params[:origin] == '*'

    super('Network.clearBrowserCookies')
    return unless params[:storageTypes].to_s.include?('local_storage')

    visited_origins.each do |origin|
      super(cmd, origin:, storageTypes: 'local_storage')
    end
  end

  def visited_origins
    execute_cdp('Page.getNavigationHistory')['entries'].filter_map { |entry| http_origin(entry['url']) }.uniq
  end

  def http_origin(url)
    uri = URI.parse(url.to_s)
    return unless %w[http https].include?(uri.scheme) && uri.host

    port = ":#{uri.port}" unless uri.port == uri.default_port
    "#{uri.scheme}://#{uri.host}#{port}"
  rescue URI::InvalidURIError
    nil
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeWildcardOriginReset)
