# frozen_string_literal: true

module Candidate
  class CompleteGroupingMember < ApplicationInteractor
    delegate :market_application, :access, to: :context

    def call
      context.already_transmitted = market_application.completed?
      complete_application

      NotifyMandataireOfCoTraitantCompletion.call!(context)
      NotifyCoTraitantOfTransmissionByMandataire.call!(context)
      CloseEditSession.call!(market_application:, access:)
    end

    private

    def complete_application
      validate_retransmitted_application if context.already_transmitted

      outcome = market_application.with_grouping_lock { transmit }
      fail_with('lots_missing_error') if outcome == :lots_missing
      fail_with('grouping_locked_error') unless outcome
    end

    def transmit
      return :lots_missing if lots_missing?

      MarkApplicationAsCompleted.call!(context) unless context.already_transmitted
      market_application.grouping_member&.mark_completed!
      true
    end

    def fail_with(message_key)
      context.fail!(message: I18n.t("candidate.market_applications.#{message_key}"))
    end

    def lots_missing?
      market_application.grouping_lots_missing?
    end

    def validate_retransmitted_application
      return if market_application.valid?

      fail_with('completion_error')
    end
  end
end
