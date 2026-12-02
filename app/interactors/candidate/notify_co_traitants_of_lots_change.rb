# frozen_string_literal: true

module Candidate
  class NotifyCoTraitantsOfLotsChange < ApplicationInteractor
    delegate :lots_change, to: :context

    def call
      return if lots_change.nil?

      lots_change.impacts.each do |member, impact|
        GroupingLotsChangeMailer.changed(member, impact.to_s, lots_change.lots_concerning(member).map(&:id)).deliver_later
      end
    end
  end
end
