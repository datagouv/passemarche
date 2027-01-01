# frozen_string_literal: true

class Api::V1::MarketApplicationsController < Api::V1::BaseController
  WIZARD_STEPS_WITH_URL = %i[application_mode lot_selection_mode grouping_legal_type grouping_composition].freeze

  before_action :find_public_market, only: %i[create]
  before_action :validate_public_market_published, only: %i[create]
  before_action :find_market_application, only: %i[attestation documents_package]
  before_action :validate_application_completed, only: %i[attestation documents_package]
  before_action :validate_attestation_available, only: %i[attestation]
  before_action :validate_documents_package_available, only: %i[documents_package]

  def create
    result = CreatePlatformMarketApplication.call(
      public_market: @public_market,
      siret: market_application_params[:siret],
      provider_user_id: market_application_params[:provider_user_id],
      **transmitted_lots
    )

    if result.success?
      status = result.created ? :created : :ok
      render json: success_response(result), status:
    else
      render json: { errors: result.errors }, status: :unprocessable_content
    end
  end

  def attestation
    send_data @market_application.attestation.download,
      filename: "attestation_FT#{@market_application.identifier}.pdf",
      type: 'application/pdf',
      disposition: 'attachment'
  end

  def documents_package
    send_data @market_application.documents_package.download,
      filename: "documents_package_FT#{@market_application.identifier}.zip",
      type: 'application/zip',
      disposition: 'attachment'
  end

  private

  def find_public_market
    @public_market = current_editor.public_markets.find_by(identifier: params[:public_market_identifier])

    return if @public_market

    render json: { error: 'Public market not found' }, status: :not_found
  end

  def validate_public_market_published
    return if @public_market.published?

    render json: { error: I18n.t('api.errors.market_not_published') }, status: :unprocessable_content
  end

  def find_market_application
    @market_application = MarketApplication.joins(:public_market)
      .where(public_markets: { editor: current_editor })
      .find_by(identifier: params[:id])

    return if @market_application

    render json: { error: 'Market application not found' }, status: :not_found
  end

  def market_application_params
    params.fetch(:market_application, {}).permit(:siret, :provider_user_id, :application_mode, lot_ids: [])
  end

  def transmitted_lots
    return {} unless params.fetch(:market_application, {}).key?(:lot_ids)

    {
      lot_ids: Array(market_application_params[:lot_ids]),
      platform_application_mode: market_application_params[:application_mode]
    }
  end

  def success_response(result)
    market_application = result.market_application
    {
      identifier: market_application.identifier,
      application_url: application_choice_url_for(result) || application_url_for(landing_application_for(result))
    }
  end

  def landing_application_for(result)
    market_application = result.market_application
    return market_application unless returning_without_mode?(result) && market_application.solo?

    groupement_application = market_application.groupement_counterpart
    groupement_application&.mandataire_of_grouping? ? groupement_application : market_application
  end

  def application_choice_url_for(result)
    market_application = result.market_application
    return unless returning_without_mode?(result)

    reopenable = market_application.individual_reopenable?
    return if market_application.startable_application_modes.empty? && !reopenable

    Rails.application.routes.url_helpers.application_choice_candidate_market_application_url(
      market_application.identifier,
      reprise: (market_application.generate_token_for(:individual_reopening) if reopenable)
    )
  end

  def returning_without_mode?(result)
    FeatureFlags::Groupement.enabled? && !result.created && transmitted_lots.empty? &&
      result.market_application.application_mode.present?
  end

  def application_url_for(market_application)
    target, step = market_application.next_required_wizard_step
    return wizard_step_url(target, step) if target

    mandataire_dashboard_url_for(market_application) ||
      Rails.application.routes.url_helpers.step_candidate_market_application_url(
        market_application.identifier,
        :company_identification
      )
  end

  def mandataire_dashboard_url_for(market_application)
    grouping_application = market_application.confirmed_mandataire_grouping_application
    return nil if grouping_application.nil?

    Rails.application.routes.url_helpers.grouping_dashboard_candidate_market_application_url(grouping_application.identifier)
  end

  def wizard_step_url(market_application, step)
    return unless WIZARD_STEPS_WITH_URL.include?(step)

    Rails.application.routes.url_helpers.public_send(:"#{step}_candidate_market_application_url", market_application.identifier)
  end

  def validate_application_completed
    return if @market_application.completed?

    render json: { error: 'Application not completed' }, status: :unprocessable_content
  end

  def validate_attestation_available
    return if @market_application.attestation.attached?

    render json: { error: 'Attestation not available' }, status: :not_found
  end

  def validate_documents_package_available
    return if @market_application.documents_package.attached?

    render json: { error: 'Documents package not available' }, status: :not_found
  end
end
