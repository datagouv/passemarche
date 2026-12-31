# frozen_string_literal: true

module IndividualReopening
  extend ActiveSupport::Concern

  REOPENING_TOKEN_VALIDITY = 1.day

  included do
    generates_token_for :individual_reopening, expires_in: REOPENING_TOKEN_VALIDITY do
      completed_at
    end
  end

  def individual_reopenable?
    solo? && completed? && !part_of_grouping? && public_market.open?
  end

  def individual_reopening_allowed?(token)
    token.present? && individual_reopenable? &&
      self.class.find_by_token_for(:individual_reopening, token.to_s) == self
  end
end
