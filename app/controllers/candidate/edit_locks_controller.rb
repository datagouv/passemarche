# frozen_string_literal: true

module Candidate
  class EditLocksController < Candidate::ApplicationController
    include Candidate::EditLockGuard

    allow_mandataire_delegation only: :update

    prepend_before_action :find_market_application

    def update
      head :no_content
    end

    private

    def find_market_application
      @market_application = MarketApplication.find_by!(identifier: params[:identifier])
    end
  end
end
