# frozen_string_literal: true

module Candidate
  class SettleMandataireEdit < ApplicationInteractor
    delegate :market_application, :access, to: :context

    def call
      return unless access.delegated?

      NotifyCoTraitantOfMandataireEdit.call!(grouping_member: market_application.grouping_member)
    end
  end
end
