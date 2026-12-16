# frozen_string_literal: true

module Candidate
  class SettleMandataireEdit < ApplicationInteractor
    delegate :market_application, :access, to: :context

    def call
      grouping_member = market_application.grouping_member
      return unless access.delegated? && grouping_member&.co_traitant?

      NotifyCoTraitantOfMandataireEdit.call!(grouping_member:)
    end
  end
end
