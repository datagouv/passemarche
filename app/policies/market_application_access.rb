# frozen_string_literal: true

class MarketApplicationAccess
  attr_reader :user, :market_application, :role

  class << self
    def resolve(user:, market_application:, session_application:)
      return if user.nil? || market_application.nil? || session_application.nil?
      return new(user:, market_application:, role: :own) if owned?(user, market_application, session_application)

      new(user:, market_application:, role: :delegated) if delegated?(user, market_application, session_application)
    end

    def mandataire_application_of(market_application)
      market_application.grouping_member&.grouping&.mandataire_market_application
    end

    private

    def owned?(user, market_application, session_application)
      return market_application.siret == session_application.siret if market_application.user_id == user.id

      session_application == market_application && market_application.accessible_by?(user)
    end

    def delegated?(user, market_application, session_application)
      return false unless market_application.co_traitant_of_grouping?

      mandataire_application = mandataire_application_of(market_application)
      mandataire_application&.user_id == user.id && mandataire_application.siret == session_application.siret
    end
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
    self.class.mandataire_application_of(market_application)
  end

  def contact_email
    delegated? ? edited_member.email : user.email
  end
end
