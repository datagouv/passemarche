# frozen_string_literal: true

module Candidate
  class NotifyCoTraitantOfTransmissionByMandataire < ApplicationInteractor
    delegate :market_application, :access, :already_transmitted, to: :context

    def call
      return if already_transmitted || !access.delegated?

      grouping_member = market_application.grouping_member
      return unless grouping_member&.co_traitant?

      GroupingFormEditedMailer.transmitted(grouping_member).deliver_later
    end
  end
end
