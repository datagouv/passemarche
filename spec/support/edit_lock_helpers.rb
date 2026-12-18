# frozen_string_literal: true

module EditLockHelpers
  def edit_lock_holder(market_application)
    market_application.reload
    market_application.edit_locked_by_user if market_application.edit_locked?
  end
end

RSpec.configure do |config|
  config.include EditLockHelpers
end
