# frozen_string_literal: true

module Candidate
  module EditLockGuard
    extend ActiveSupport::Concern
    include Candidate::WizardRoutable

    included do
      before_action :hold_edit_lock
    end

    private

    def hold_edit_lock
      return unless @market_application&.co_traitant_of_grouping?
      return refuse_locked_edition if @market_application.stale_edit_lock_token?(submitted_edit_lock_token)
      return check_edit_lock if request.get? && request.format.json?
      return refuse_locked_edition if edit_lock_token_missing?

      take_edit_lock
    end

    def edit_lock_token_missing?
      !read_request? && submitted_edit_lock_token.blank?
    end

    def read_request?
      request.get? || request.head?
    end

    def submitted_edit_lock_token
      params[:edit_lock_token].presence || request.headers['X-Edit-Lock-Token']
    end

    def take_edit_lock
      return refuse_locked_edition unless @market_application.lock_edit!(current_access.user)

      @held_edit_lock_application = @market_application
      @edit_lock_refused_path = edit_lock_refused_path
    end

    def check_edit_lock
      refuse_locked_edition if @market_application.edit_locked_by_someone_else?(current_access.user)
    end

    def refuse_locked_edition
      return head :locked if request.format.json?

      flash[:alert] = t('candidate.edit_lock.unsaved') unless read_request?
      redirect_to edit_lock_refused_path
    end

    def edit_lock_refused_path
      grouping_member_dashboard_path(@market_application, modification_en_cours: @market_application.grouping_member.id) ||
        candidate_dashboard_path
    end
  end
end
