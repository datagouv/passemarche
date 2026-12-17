# frozen_string_literal: true

module Candidate
  class EditLocksController < Candidate::ApplicationController
    include Candidate::EditLockGuard

    allow_mandataire_delegation only: %i[update destroy]

    prepend_before_action :find_market_application
    skip_before_action :hold_edit_lock, only: :destroy

    def update
      render json: { locked_until: @market_application.edit_locked_until&.iso8601(6) }
    end

    def destroy
      locked_until = Time.zone.iso8601(params.require(:locked_until))
      @market_application.unlock_edit!(current_access.user, locked_until:)
      head :no_content
    rescue ArgumentError
      head :bad_request
    end

    private

    def find_market_application
      @market_application = MarketApplication.find_by!(identifier: params[:identifier])
    end
  end
end
