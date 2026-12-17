# frozen_string_literal: true

class Grouping::EditLockedModalComponent < ViewComponent::Base
  include Candidate::WizardStepPaths

  MODAL_ID = 'edit-locked-modal'

  def initialize(member:, dashboard_application:, market_with_lots:)
    @member = member
    @dashboard_application = dashboard_application
    @market_with_lots = market_with_lots
  end

  private

  attr_reader :member, :dashboard_application, :market_with_lots

  def own_form?
    dashboard_application == member.market_application
  end

  def own_form_path
    wizard_step_path(member.market_application, member.form_entry_step(market_with_lots:))
  end

  def mandataire_edition_path
    grouping_member_edition_candidate_market_application_path(dashboard_application.identifier, member)
  end

  def consultation_path
    consultation_candidate_market_application_path(member.market_application.identifier)
  end
end
