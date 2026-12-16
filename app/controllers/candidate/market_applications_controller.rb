# frozen_string_literal: true

module Candidate
  class MarketApplicationsController < Candidate::ApplicationController
    include Wicked::Wizard
    include Candidate::MarketApplicationGuard
    include Candidate::ApplicationModeGuard
    include Candidate::EditLockGuard

    allow_mandataire_delegation only: %i[show update]

    prepend_before_action :set_steps
    prepend_before_action :find_market_application
    before_action :set_wizard_steps
    skip_before_action :check_application_editable, only: %i[retry_sync destroy]
    skip_before_action :hold_edit_lock, only: %i[retry_sync destroy]
    skip_before_action :redirect_to_application_mode_choice, only: %i[destroy]

    def show
      Candidate::StartMarketApplication.call(market_application: @market_application) if step == :market_information

      if step == :api_data_recovery_status
        Candidate::EnqueueApiDataFetch.call(market_application: @market_application)
        @api_block_status_presenter = ApiBlockStatusPresenter.new(@market_application)
        @presenter = presenter
        @back_path = back_path_before_wizard
      end

      respond_to do |format|
        format.html { render_html_step }
        format.json { render_json_step }
      end
    end

    def update
      result = MarketApplicationStepUpdateService.call(
        @market_application, step.to_sym, market_application_params, access: current_access, draft: draft_requested?
      )

      handle_service_result(result)
    end

    def destroy
      result = DeleteMarketApplication.call(market_application: @market_application)

      return redirect_to candidate_dashboard_path, alert: t('candidate.market_applications.delete_failure') unless result.success?

      update_session_after_deletion(result.next_application)
      redirect_to after_deletion_path(result.next_application), notice: t('candidate.market_applications.delete_success')
    end

    def retry_sync
      @market_application.update!(sync_status: :sync_pending)

      queue_webhook_and_redirect(notice: t('candidate.market_application.sync_retry_initiated'))
    end

    private

    def update_session_after_deletion(next_application)
      if next_application
        session[:market_application_identifier] = next_application.identifier
      else
        clear_candidate_authentication_session
      end
    end

    def after_deletion_path(next_application)
      next_application ? candidate_dashboard_path : root_path
    end

    def handle_service_result(result)
      # Apply flash messages from service
      result[:flash_messages].each do |key, value|
        flash.now[key] = value
      end

      return redirect_to completion_redirect_path if result[:completed]
      return redirect_after_draft if result[:draft] && result[:success]

      render_step_result(result[:success])
    end

    def render_step_result(success)
      if success
        render_wizard(@market_application)
      elsif custom_view_exists?
        render_wizard(nil, status: :unprocessable_entity)
      else
        render 'generic_step', locals: { step: }, status: :unprocessable_content
      end
    end

    def completion_redirect_path
      return candidate_sync_status_path(@market_application.identifier) if @market_application.co_traitant_of_grouping? && current_access.own?

      locked_application_redirect_path
    end

    def draft_requested?
      params[:draft].present? && @market_application.part_of_grouping?
    end

    def redirect_after_draft
      redirect_to grouping_member_dashboard_path(@market_application) || wizard_path,
        notice: t('candidate.market_applications.draft_saved')
    end

    def set_wizard_steps
      @wizard_steps = presenter.stepper_steps
    end

    def set_steps
      self.steps = presenter.wizard_steps
    end

    def find_market_application
      @market_application = MarketApplication
        .includes(
          :lots,
          public_market: %i[lots market_attributes],
          market_attribute_responses: :market_attribute
        )
        .find_by!(identifier: params[:identifier])
    end

    def presenter
      @presenter ||= MarketApplicationPresenter.new(@market_application)
    end

    def custom_view_exists?
      lookup_context.exists?(step.to_s, 'candidate/market_applications', false)
    end

    def market_application_params
      permitted_params = params.fetch(:market_application, {}).permit(
        :attests_no_exclusion_motifs
      )

      permitted_params[:market_attribute_responses_attributes] = permitted_nested_attributes if params[:market_application] && params[:market_application][:market_attribute_responses_attributes]

      permitted_params
    end

    def permitted_nested_attributes
      nested_params = params.dig(:market_application, :market_attribute_responses_attributes)
      return {} unless nested_params

      # Validation is handled at the model level
      nested_params.permit!
    end

    def back_path_before_wizard
      return wizard_step_path(@market_application, :lot_selection) if @market_application.step_after_company_identification == :lot_selection

      form_hub_path(@market_application)
    end

    def finish_wizard_path
      root_path
    end

    def render_html_step
      prefill_blank_email_responses

      if custom_view_exists?
        render_wizard
      else
        render 'generic_step', locals: { step: }
      end
    end

    def prefill_blank_email_responses
      Candidate::PrefillEmailAttributeResponses.call(
        market_application: @market_application,
        candidate_email: current_access.contact_email
      )
    end

    def render_json_step
      if step == :api_data_recovery_status
        set_no_cache_headers
        render json: { api_fetch_status: @market_application.api_fetch_status }
      elsif step == :summary
        set_no_cache_headers
        result = Candidate::PrepareDocumentScanStatus.call(market_application: @market_application, view_context:)
        render json: result.scan_status
      else
        head :not_found
      end
    end
  end
end
