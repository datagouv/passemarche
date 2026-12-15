# frozen_string_literal: true

class GroupingFormEditedEmailComponent < ViewComponent::Base
  SCOPE = 'grouping_form_edited_mailer.edited'

  def initialize(url:, market_name:, mandataire_name:)
    @url = url
    @market_name = market_name
    @mandataire_name = mandataire_name
  end

  def call
    render EmailComponent.new(EmailComponent::Content.new(
      title: t('title', scope: SCOPE),
      intro:,
      cta_label: t('cta', scope: SCOPE),
      url: @url
    ))
  end

  private

  def intro
    t('intro', scope: SCOPE, mandataire_name: @mandataire_name, market_name: @market_name)
  end
end
