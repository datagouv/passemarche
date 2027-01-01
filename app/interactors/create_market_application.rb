# frozen_string_literal: true

class CreateMarketApplication < ApplicationInteractor
  delegate :public_market, :siret, :provider_user_id, to: :context

  def call
    return find_or_start_platform_groupement if platform_groupement?

    current_application = find_application || mandataire_application_without_mode

    return create_new_application unless current_application
    return handle_recandidature(current_application) if recandidature?(current_application)

    context.market_application = current_application
  end

  private

  def find_application
    MarketApplication.outside_co_traitance.matching_mode(context.application_mode).find_by(public_market:, siret:)
  end

  def platform_groupement?
    FeatureFlags::Groupement.enabled? && context.platform_application_mode.to_s == 'groupement'
  end

  def find_or_start_platform_groupement
    existing = mandataire_application || undecided_application
    return context.market_application = existing if existing

    solo_application = find_application
    return create_new_application unless solo_application

    start_groupement_after(solo_application)
  end

  def mandataire_application_without_mode
    mandataire_application if FeatureFlags::Groupement.enabled? && context.application_mode.blank?
  end

  def mandataire_application
    GroupingMember.mandataire.find_by(public_market:, siret:)&.market_application
  end

  def undecided_application
    MarketApplication.outside_co_traitance.find_by(public_market:, siret:, application_mode: nil)
  end

  def start_groupement_after(solo_application)
    result = Candidate::StartAdditionalApplication.call(
      market_application: solo_application, application_mode: 'groupement', provider_user_id:
    )
    context.fail!(errors: result.errors) if result.failure?

    context.market_application = result.market_application
    context.created = true
  end

  def recandidature?(application)
    application.completed? && !application.part_of_grouping? && !reopening_left_to_candidate?(application)
  end

  def reopening_left_to_candidate?(application)
    FeatureFlags::Groupement.enabled? && context.application_mode.blank? && application.application_mode.present?
  end

  def handle_recandidature(application)
    return context.market_application = application unless public_market.open?

    reset_existing_application(application)
  end

  def reset_existing_application(application)
    ResetMarketApplication.call!(market_application: application)
    context.market_application = application
  end

  def create_new_application
    application = MarketApplication.new(public_market:, siret:, provider_user_id:, application_mode: context.application_mode)

    if application.save
      context.market_application = application
      context.created = true
    else
      context.fail!(errors: errors_from(application))
    end
  end

  def errors_from(record)
    record.errors.each_with_object({}) do |error, hash|
      (hash[error.attribute] ||= []) << error.message
    end
  end
end
