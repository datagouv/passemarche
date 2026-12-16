# frozen_string_literal: true

module Candidate
  class ReleaseEditLock < ApplicationInteractor
    delegate :market_application, :access, to: :context

    def call
      market_application.unlock_edit!(access.user)
    end
  end
end
