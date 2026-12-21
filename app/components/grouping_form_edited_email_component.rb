# frozen_string_literal: true

class GroupingFormEditedEmailComponent < ViewComponent::Base
  def initialize(url:, market_name:, mandataire_name:, event: 'edited')
    @url = url
    @market_name = market_name
    @mandataire_name = mandataire_name
    @event = event
  end

  def call
    render EmailComponent.new(EmailComponent::Content.new(
      title: t('title', scope: event_scope),
      intro:,
      cta_label: t('cta', scope: event_scope),
      url: @url
    ))
  end

  private

  def event_scope
    "grouping_form_edited_mailer.#{@event}"
  end

  def intro
    t('intro', scope: event_scope, mandataire_name: @mandataire_name, market_name: @market_name)
  end
end
