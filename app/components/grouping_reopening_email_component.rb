# frozen_string_literal: true

class GroupingReopeningEmailComponent < ViewComponent::Base
  def initialize(market_name:, mandataire_name:)
    @market_name = market_name
    @mandataire_name = mandataire_name
  end

  def call
    render EmailComponent.new(EmailComponent::Content.new(
      title: t('grouping_reopening_mailer.reopened.subject'),
      intro:
    ))
  end

  private

  def intro
    "#{reopening_explanation}<br><br>" \
    "#{t('grouping_reopening_mailer.reopened.body')}".html_safe
  end

  def reopening_explanation
    t('grouping_reopening_mailer.reopened.intro',
      mandataire_name: "<strong>#{ERB::Util.html_escape(@mandataire_name)}</strong>",
      market_name: ERB::Util.html_escape(@market_name))
  end
end
