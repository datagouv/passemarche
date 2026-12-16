# frozen_string_literal: true

class Grouping::MemberActionsComponent < ViewComponent::Base
  include Candidate::WizardStepPaths

  def initialize(member:, market_application:, presenter:)
    @member = member
    @market_application = market_application
    @presenter = presenter
  end

  private

  attr_reader :member, :market_application, :presenter

  def actions
    presenter.member_actions(member)
  end

  def member_application_identifier
    presenter.member_application_identifier(member)
  end

  def entry_path
    wizard_step_path(member.market_application, member.form_entry_step(market_with_lots: presenter.market_with_lots?))
  end

  def co_traitant_edition_path
    grouping_member_edition_candidate_market_application_path(market_application.identifier, member)
  end

  def co_traitant_edition_label
    t('candidate.grouping_dashboard.action_edit_co_traitant_label', company_name: presenter.member_display_name(member))
  end

  def invitation_sent?
    presenter.member_invitation_sent?(member)
  end

  def invitation_url
    candidate_grouping_invitation_url(presenter.member_invitation_token(member))
  end
end
