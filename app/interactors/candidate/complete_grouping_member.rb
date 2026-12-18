# frozen_string_literal: true

module Candidate
  class CompleteGroupingMember < ApplicationInteractor
    delegate :market_application, :access, to: :context

    def call
      complete_application

      NotifyMandataireOfCoTraitantCompletion.call!(context)
      NotifyCoTraitantOfTransmissionByMandataire.call!(context)
      CloseEditSession.call!(market_application:, access:)
    end

    private

    def complete_application
      outcome = market_application.with_grouping_lock { transmit }
      fail_with('completion_error') if outcome == :invalid
      fail_with('lots_missing_error') if outcome == :lots_missing
      fail_with('grouping_locked_error') unless outcome
    end

    def transmit
      market_application.reload
      context.already_transmitted = already_transmitted?
      blocking_reason = transmission_blocking_reason
      return blocking_reason if blocking_reason

      MarkApplicationAsCompleted.call!(context) unless context.already_transmitted
      market_application.grouping_member&.mark_completed!
      true
    end

    def fail_with(message_key)
      context.fail!(message: I18n.t("candidate.market_applications.#{message_key}"))
    end

    def transmission_blocking_reason
      return :invalid if context.already_transmitted && !market_application.valid?

      :lots_missing if lots_missing?
    end

    def already_transmitted?
      member = market_application.grouping_member
      member ? member.already_transmitted? : market_application.completed?
    end

    def lots_missing?
      market_application.grouping_lots_missing?
    end
  end
end
