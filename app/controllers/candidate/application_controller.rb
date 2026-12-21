# frozen_string_literal: true

module Candidate
  class ApplicationController < ::ApplicationController
    include Candidate::Authentication
    include Candidate::WebhookSubmission

    layout 'candidate'

    helper_method :held_edit_lock_application

    before_action :require_candidate_authentication
    before_action :set_paper_trail_whodunnit

    private

    attr_reader :held_edit_lock_application

    def user_for_paper_trail
      ActionView::RecordIdentifier.dom_id(current_candidate) if current_candidate
    end
  end
end
