# frozen_string_literal: true

module EditLockHelpers
  def edit_lock_holder(market_application)
    market_application.reload
    market_application.edit_locked_by_user if market_application.edit_locked?
  end

  def edit_session_headers(market_application)
    edit_lock_token = SecureRandom.urlsafe_base64(24)
    market_application.update!(edit_lock_token:)
    { 'X-Edit-Lock-Token' => edit_lock_token }
  end
end

RSpec.configure do |config|
  config.include EditLockHelpers
end
