# frozen_string_literal: true

module Candidate
  class NotifyCoTraitantOfMandataireEdit < ApplicationInteractor
    delegate :grouping_member, to: :context

    def call
      return unless grouping_member.consume_mandataire_edit!

      GroupingFormEditedMailer.edited(grouping_member).deliver_later
    end
  end
end
