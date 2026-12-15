# frozen_string_literal: true

class Grouping::AlertComponent < ViewComponent::Base
  renders_one :action

  def initialize(type:, title: nil)
    @type = type
    @title = title
  end

  private

  attr_reader :type, :title

  def alert_classes
    ['fr-alert', "fr-alert--#{type}", ('fr-alert--sm' if title.blank?), 'fr-mb-3w'].compact.join(' ')
  end
end
