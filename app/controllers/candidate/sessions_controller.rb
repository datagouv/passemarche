# frozen_string_literal: true

module Candidate
  class SessionsController < Candidate::ApplicationController
    include Candidate::WizardRoutable
    include Candidate::MagicLinkSession

    skip_before_action :require_candidate_authentication
    skip_before_action :set_paper_trail_whodunnit

    def new
      @market_application = MarketApplication.find_by(identifier: params[:market_application_id])
    end

    def create
      result = Candidate::RequestMagicLink.call(magic_link_request_params)

      result.success? ? handle_magic_link_sent(result) : handle_magic_link_failed(result)
    end

    def sent
      @reconnection_market_name = session.delete(:reconnection_market_name)
      @magic_link_url = session.delete(:magic_link_url)
    end

    def verify
      user = User.find_by_token_for(:magic_link, params[:token])
      market_application = MarketApplication.find_by(identifier: params[:market_application_id])

      return invalid_token unless user && market_application&.accessible_by?(user)

      sign_in_candidate(user, market_application)
    end

    def destroy
      session.delete(:user_id)
      session.delete(:market_application_identifier)
      redirect_to root_path
    end

    private

    def sign_in_candidate(user, market_application)
      PaperTrail.request(whodunnit: ActionView::RecordIdentifier.dom_id(user)) do
        reconnection = market_application.user_id.present?
        link_candidate_to_application(user, market_application) unless reconnection
        market_application.grouping_member&.mark_connected!
      end
      session[:user_id] = user.id
      session[:market_application_identifier] = market_application.identifier
      redirect_to first_step_path(market_application)
    end

    def link_candidate_to_application(user, market_application)
      counterpart = market_application.groupement_counterpart || market_application.solo_counterpart
      market_application.update!(user:)
      counterpart&.update!(user:)
    end

    def first_step_path(market_application)
      choice_path = stored_application_choice_path(market_application)
      return choice_path if choice_path

      dashboard_path = confirmed_grouping_dashboard_path(market_application)
      return dashboard_path if dashboard_path

      return completed_application_path(market_application) if market_application.completed?

      next_required_wizard_step_path(market_application)
    end

    def stored_application_choice_path(market_application)
      stored_uri = URI.parse(session.delete(:return_to).to_s)
      identifier = market_application.identifier
      return unless stored_uri.path == application_choice_candidate_market_application_path(identifier)

      reprise = Rack::Utils.parse_query(stored_uri.query)['reprise'].presence
      application_choice_candidate_market_application_path(identifier, reprise:)
    rescue URI::InvalidURIError
      nil
    end

    def completed_application_path(market_application)
      return deadline_passed_candidate_market_application_path(market_application.identifier) unless market_application.public_market.open?

      candidate_sync_status_path(market_application.identifier)
    end

    def handle_magic_link_sent(result)
      clear_candidate_authentication_session
      store_reconnection_context(result)
      store_magic_link_url(result.magic_link_url)
      redirect_to sent_candidate_sessions_path
    end

    def handle_magic_link_failed(result)
      @errors = result.errors
      @submitted_siret = params[:siret]
      @submitted_email = params[:email]
      @market_application = MarketApplication.find_by(identifier: params[:market_application_id])
      @grouping_member = GroupingMember.find_by(invitation_token: params[:invitation_token])
      @invitation_token = params[:invitation_token]
      render 'candidate/sessions/new', status: :unprocessable_content
    end

    def magic_link_request_params
      {
        email: params[:email],
        siret: params[:siret],
        market_application_id: params[:market_application_id],
        invitation_token: params[:invitation_token]
      }
    end

    def store_reconnection_context(result)
      return unless result.reconnection

      session[:reconnection_market_name] = result.market_application.public_market.name
    end

    def invalid_token
      redirect_to new_candidate_sessions_path(market_application_id: params[:market_application_id]),
        alert: t('candidate.sessions.invalid_token')
    end
  end
end
