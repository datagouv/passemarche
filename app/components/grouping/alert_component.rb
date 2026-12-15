# frozen_string_literal: true

class Grouping::AlertComponent < ViewComponent::Base
  def initialize(type:, title: nil, small_text: false)
    @type = type
    @title = title
    @small_text = small_text
  end

  private

  attr_reader :type, :title, :small_text

  def alert_classes
    ['fr-alert', "fr-alert--#{type}", ('fr-alert--sm' if title.blank?), 'fr-mb-3w'].compact.join(' ')
  end
end
