# frozen_string_literal: true

Given('the grouping has invited the co-traitant {string} with SIRET {string} and email {string}') do |company_name, siret, email|
  create(:grouping_member, :co_traitant, grouping: mandataire_grouping, siret:, email:, company_name:,
    **invitation_sent_attributes)
end

Given('I am authenticated as the mandataire of this grouping') do
  mandataire_user = @market_application.user
  mandataire_user.update!(authentication_token_sent_at: Time.current)
  visit verify_candidate_sessions_path(
    token: mandataire_user.generate_token_for(:magic_link), market_application_id: @market_application.identifier
  )
end

Given('the co-traitant {string} has transmitted their form') do |siret|
  member = GroupingMember.find_by!(siret:)
  application = create(:market_application, public_market: @public_market, application_mode: :groupement, siret:)
  application.complete!
  member.update!(market_application: application, status: :completed)
end

When('I edit the form of the co-traitant {string}') do |siret|
  member = GroupingMember.find_by!(siret:)
  within("#grouping_member_actions_#{member.id}") { click_on 'Modifier' }
end

When('I go on to the next step of the form') do
  click_button 'Suivant'
end

When('I visit the form step {string} of the co-traitant {string}') do |step, siret|
  application = GroupingMember.find_by!(siret:).market_application
  visit step_candidate_market_application_path(application.identifier, step)
end

Then('I should see the form banner for {string}') do |company_name|
  within('.fr-notice--info') do
    expect(page).to have_content('Formulaire de candidature du co-traitant :')
    expect(page).to have_content(company_name)
  end
end

Then('I should be on the lot selection of the co-traitant {string}') do |siret|
  application = GroupingMember.find_by!(siret:).market_application
  expect(page).to have_current_path(lot_selection_candidate_market_application_path(application.identifier))
end

Then('{string} should not receive the email {string}') do |email, subject|
  expect(ActionMailer::Base.deliveries.map { |mail| [mail.to, mail.subject] }).not_to include([[email], subject])
end

When('the edit session of the mandataire is over') do
  travel(GroupingMember::EDIT_SESSION_TIMEOUT + 1.minute)
  ActiveJob::Base.queue_adapter.perform_due_jobs
end
