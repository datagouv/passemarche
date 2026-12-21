# frozen_string_literal: true

module Candidate
  module Authentication
    extend ActiveSupport::Concern

    included do
      class_attribute :mandataire_delegation_actions, instance_writer: false, default: []
      helper_method :current_access
    end

    class_methods do
      def allow_mandataire_delegation(only:)
        self.mandataire_delegation_actions = Array(only).map(&:to_s)
      end
    end

    private

    def require_candidate_authentication
      return if candidate_authenticated?
      return redirect_to_mandataire_dashboard if resolved_access&.delegated?
      return head :unauthorized if request.format.json?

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

      access = resolved_access
      @current_access = access if access&.own? || mandataire_delegation_actions.include?(action_name)
    end

    def resolved_access
      return @resolved_access if defined?(@resolved_access)

      @resolved_access = MarketApplicationAccess.resolve(
        user: current_candidate, market_application: @market_application, session_application:
      )
    end

    def candidate_authenticated?
      return false unless current_candidate

      return session_siret.present? unless @market_application

      ensure_market_application_in_session

      current_access.present?
    end

    def redirect_to_mandataire_dashboard
      redirect_to grouping_dashboard_candidate_market_application_path(resolved_access.mandataire_application.identifier)
    end

    def clear_candidate_authentication_session
      session.delete(:user_id)
      session.delete(:market_application_identifier)
    end
  end
end
