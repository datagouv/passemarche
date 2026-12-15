# frozen_string_literal: true

module Candidate
  module Authentication
    extend ActiveSupport::Concern

    private

    def require_candidate_authentication
      return if candidate_authenticated?

      clear_candidate_authentication_session
      session[:return_to] = request.original_url
      render 'candidate/sessions/new'
    end

    def ensure_market_application_in_session
      session[:market_application_identifier] ||= @market_application.identifier
    end

    def session_application
      identifier = session[:market_application_identifier]
      return @session_application if @session_application&.identifier == identifier

      @session_application = MarketApplication.find_by(identifier:)
    end

    def session_siret
      session_application&.siret
    end

    def current_access
      return @current_access if defined?(@current_access)

      @current_access = MarketApplicationAccess.resolve(
        user: current_candidate, market_application: @market_application, session_application:
      )
    end

    def candidate_authenticated?
      return false unless current_candidate

      return session_siret.present? unless @market_application

      ensure_market_application_in_session

      current_access&.own? || false
    end

    def clear_candidate_authentication_session
      session.delete(:user_id)
      session.delete(:market_application_identifier)
    end
  end
end
