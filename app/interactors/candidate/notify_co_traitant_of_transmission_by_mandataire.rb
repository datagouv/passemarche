# frozen_string_literal: true

module Candidate
  class NotifyCoTraitantOfTransmissionByMandataire < ApplicationInteractor
    delegate :market_application, :access, :already_transmitted, to: :context

    def call
      return if already_transmitted || !access.delegated?

      GroupingFormEditedMailer.transmitted(market_application.grouping_member).deliver_later
    end
  end
end
