# frozen_string_literal: true

class GroupingLotsChangeEmailComponent < ViewComponent::Base
  def initialize(variant:, details:, url:)
    @variant = variant
    @details = details
    @url = url
  end

  def call
    render EmailComponent.new(EmailComponent::Content.new(
      title: t('subject', scope: variant_scope),
      intro:,
      cta_label: @url && t('cta', scope: variant_scope),
      url: @url
    ))
  end

  private

  def variant_scope
    "grouping_lots_change_mailer.#{@variant}"
  end

  def intro
    "#{change_explanation}<br><br>#{ERB::Util.html_escape(t('body', scope: variant_scope))}".html_safe
  end

  def change_explanation
    escaped_details = @details.transform_values { |value| ERB::Util.html_escape(value) }
    t('intro', scope: variant_scope, **escaped_details,
      mandataire_name: "<strong>#{escaped_details[:mandataire_name]}</strong>")
  end
end
