# frozen_string_literal: true

module Candidate
  class NotifyCoTraitantOfMandataireEdit < ApplicationInteractor
    delegate :market_application, to: :context

    def call
      grouping_member = market_application.grouping_member
      return unless grouping_member&.co_traitant?
      return unless grouping_member.consume_mandataire_edit!

      GroupingFormEditedMailer.edited(grouping_member).deliver_later
    end
  end
end
