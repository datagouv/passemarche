# frozen_string_literal: true

class MarketApplicationAccess
  ROLES = %i[own delegated].freeze

  attr_reader :user, :market_application, :role

  def self.resolve(user:, market_application:, session_application:)
    return if user.nil? || market_application.nil? || session_application.nil?

    ROLES.each do |role|
      access = new(user:, market_application:, role:)
      return access if access.granted_for?(session_application)
    end

    nil
  end

  def initialize(user:, market_application:, role:)
    @user = user
    @market_application = market_application
    @role = role
  end

  def own?
    role == :own
  end

  def delegated?
    role == :delegated
  end

  def edited_member
    market_application.grouping_member
  end

  def mandataire_application
    edited_member&.grouping&.mandataire_market_application
  end

  def contact_email
    delegated? ? edited_member.email : user.email
  end

  def granted_for?(session_application)
    own? ? own_granted_for?(session_application) : delegated_granted_for?(session_application)
  end

  private

  def own_granted_for?(session_application)
    return market_application.siret == session_application.siret if market_application.user_id == user.id

    session_application == market_application && market_application.accessible_by?(user)
  end

  def delegated_granted_for?(session_application)
    return false unless market_application.co_traitant_of_grouping?

    mandataire = mandataire_application
    mandataire.present? && mandataire.user_id == user.id && mandataire.siret == session_application.siret
  end
end
