# frozen_string_literal: true

class MarketApplicationStepUpdateService < ApplicationService
  attr_reader :flash_messages

  def initialize(market_application, step, params = {}, access:, draft: false)
    @market_application = market_application
    @step = step
    @params = params
    @access = access
    @draft = draft
    @flash_messages = {}
  end

  def call
    return close_draft_session if draft && step == :summary

    case step
    when :api_data_recovery_status
      handle_navigation_only_step
    when :market_information
      handle_market_information_step
    when :summary
      handle_summary_completion
    else
      handle_generic_step
    end
  end

  private

  attr_reader :market_application, :step, :params, :access, :draft

  def close_draft_session
    Candidate::CloseEditSession.call(market_application:, access:)
    build_result(true)
  end

  def handle_navigation_only_step
    build_result(true)
  end

  def handle_market_information_step
    market_application.with_grouping_edit_lock(by_mandataire:) { true }
    build_result(true)
  end

  def handle_generic_step
    if save_step
      market_application.market_attribute_responses.reload
      Candidate::CloseEditSession.call(market_application:, access:) if draft
      build_result(true)
    else
      handle_step_failure
    end
  end

  def save_step
    market_application.with_grouping_edit_lock(by_mandataire:) do
      market_application.assign_attributes(attributes_to_assign)
      changed = market_application.changed_for_autosave?
      market_application.save(context: step) || raise(ActiveRecord::Rollback)
      market_application.note_grouping_edit(by_mandataire:) if changed
      true
    end
  end

  def handle_step_failure
    @flash_messages[:alert] = I18n.t('candidate.market_applications.draft_failed') if draft
    build_result(false)
  end

  def handle_summary_completion
    return handle_grouping_member_completion if market_application.grouping_member

    result = CompleteMarketApplication.call(market_application:)
    result.success? ? build_result(true, completed: true) : handle_completion_failure(result.message)
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotFound => e
    Rails.logger.error "Error completing market application #{market_application.identifier}: #{e.message}"
    handle_completion_failure(I18n.t('candidate.market_applications.completion_error'))
  end

  def handle_grouping_member_completion
    result = Candidate::CompleteGroupingMember.call(market_application:, access:)
    result.success? ? build_result(true, completed: true) : handle_completion_failure(result.message)
  end

  def handle_completion_failure(message)
    @flash_messages[:alert] = message
    build_result(false)
  end

  def attributes_to_assign
    responses_params = params[:market_attribute_responses_attributes]
    return params if responses_params.blank?

    params.except(:market_attribute_responses_attributes).to_h.merge(
      market_attribute_responses_attributes: Candidate::PermitMarketAttributeResponses.call(
        market_application:, params: responses_params
      )
    )
  end

  def build_result(success, additional_data = {})
    result = { success:, market_application:, flash_messages: }
    result[:draft] = true if draft
    result.merge(additional_data)
  end

  def by_mandataire
    access.delegated?
  end
end
