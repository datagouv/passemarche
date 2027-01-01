# frozen_string_literal: true

module Candidate
  class StartAdditionalApplication < ApplicationInteractor
    ALLOWED_MODES = %w[solo groupement].freeze

    delegate :market_application, to: :context

    def call
      fail_invalid_mode unless ALLOWED_MODES.include?(application_mode)
      fail_deadline_passed unless public_market.open?

      public_market.with_lock { start_application }
    end

    private

    delegate :public_market, :siret, to: :market_application

    def application_mode
      context.application_mode.to_s
    end

    def start_application
      fail_deadline_passed unless public_market.open?
      application_mode == 'solo' ? ensure_no_solo_application : ensure_not_mandataire

      context.market_application = create_application
      context.created = true
      create_grouping if application_mode == 'groupement'
    end

    def ensure_no_solo_application
      return unless MarketApplication.exists?(public_market:, siret:, application_mode: :solo)

      context.fail!(errors: { application_mode: [I18n.t('candidate.validations.already_solo')] })
    end

    def ensure_not_mandataire
      return unless GroupingMember.mandataire.exists?(public_market:, siret:)

      context.fail!(errors: { application_mode: [I18n.t('candidate.validations.already_mandataire')] })
    end

    def create_application
      application = MarketApplication.new(
        public_market:,
        siret:,
        user: market_application.user,
        provider_user_id: context.provider_user_id || market_application.provider_user_id,
        application_mode:
      )
      return application if application.save

      context.fail!(errors: application.errors.to_hash)
    end

    def create_grouping
      result = Candidate::CreateMandataireGrouping.call(market_application: context.market_application)
      return if result.success?

      context.fail!(errors: result.errors)
    end

    def fail_invalid_mode
      context.fail!(errors: { application_mode: [I18n.t('candidate.validations.application_mode_invalid')] })
    end

    def fail_deadline_passed
      context.fail!(errors: { base: [I18n.t('candidate.validations.deadline_passed_for_new_application')] })
    end
  end
end
