# frozen_string_literal: true

module Candidate
  class CreateMandataireGrouping < ApplicationInteractor
    delegate :market_application, to: :context

    def call
      ActiveRecord::Base.transaction do
        grouping = Grouping.create(public_market: market_application.public_market, mixte: context.mixte || false)
        context.fail!(errors: { grouping: grouping.errors.full_messages }) unless grouping.persisted?

        create_mandataire_member(grouping)
        context.grouping = grouping
      end
    end

    private

    def create_mandataire_member(grouping)
      member = grouping.grouping_members.create(mandataire_member_attributes)

      return fail_already_mandataire if uniqueness_error?(member)

      context.fail!(errors: { grouping_member: member.errors.full_messages }) unless member.persisted?
    rescue ActiveRecord::RecordNotUnique
      fail_already_mandataire
    end

    def mandataire_member_attributes
      {
        role: :mandataire,
        status: :to_prepare,
        siret: market_application.siret,
        email: market_application.user&.email,
        market_application:
      }
    end

    def uniqueness_error?(member)
      member.errors.of_kind?(:siret, :taken) || member.errors.of_kind?(:grouping_id, :taken)
    end

    def fail_already_mandataire
      context.fail!(errors: { application_mode: [I18n.t('candidate.validations.already_mandataire')] })
    end
  end
end
