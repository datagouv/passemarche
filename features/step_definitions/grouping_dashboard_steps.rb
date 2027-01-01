# frozen_string_literal: true

def mandataire_grouping
  Grouping.joins(:mandataire_grouping_member)
    .find_by(mandataire_grouping_member: { market_application_id: @market_application.id })
end

Then('I should be on the grouping dashboard') do
  expect(page).to have_current_path(
    grouping_dashboard_candidate_market_application_path(@market_application.identifier),
    ignore_query: true
  )
end

When('I visit the grouping dashboard') do
  visit grouping_dashboard_candidate_market_application_path(@market_application.identifier)
end

When('I visit the grouping dashboard directly') do
  visit grouping_dashboard_candidate_market_application_path(@market_application.identifier)
end

Then('the co-traitant {string} should have status {string}') do |siret, status|
  member = GroupingMember.find_by!(siret:)
  within("#grouping_member_row_#{member.id}") { expect(page).to have_content(/#{Regexp.escape(status)}/i, normalize_ws: true) }
end

Then('the co-traitant {string} should have the action {string}') do |siret, action_label|
  member = GroupingMember.find_by!(siret:)
  within("#grouping_member_actions_#{member.id}") { expect(page).to have_content(action_label) }
end

VALID_TEST_SIRETS = %w[80245139601003 80245139601011 80245139601029].freeze

def invitation_sent_attributes
  { invitation_token: SecureRandom.urlsafe_base64(32), invitation_token_created_at: Time.current }
end

Given('every member of the grouping is completed') do
  grouping = mandataire_grouping
  grouping.mandataire_grouping_member.update!(status: :completed)
  create(:grouping_member, :co_traitant, grouping:, siret: VALID_TEST_SIRETS[0], **invitation_sent_attributes) if grouping.grouping_members.co_traitant.none?
  grouping.grouping_members.co_traitant.each_with_index do |member, index|
    member_application = member.market_application ||
                         create(:market_application, public_market: @public_market, application_mode: :groupement,
                           siret: VALID_TEST_SIRETS[index])
    member.update!(status: :completed, market_application: member_application, **invitation_sent_attributes)
  end
end

Given('a co-traitant of the grouping is in progress') do
  grouping = mandataire_grouping
  member_application = create(:market_application, public_market: @public_market, application_mode: :groupement,
    siret: VALID_TEST_SIRETS[0])
  create(:grouping_member, :co_traitant, grouping:, status: :in_progress, market_application: member_application,
    siret: VALID_TEST_SIRETS[0], **invitation_sent_attributes)
end

Given('the candidate application also has a solo counterpart on the same market') do
  grouping = mandataire_grouping
  create(:grouping_member, :co_traitant, grouping:, siret: VALID_TEST_SIRETS[0], **invitation_sent_attributes)

  solo_application = create(:market_application, public_market: @public_market, siret: @market_application.siret,
    application_mode: :solo, user: @market_application.user)
  @market_application.update!(user: @user) if @market_application.user.nil?
  solo_application.update!(user: @market_application.user)
end

Given('the solo counterpart has been transmitted') do
  MarketApplication.find_by!(public_market: @public_market, siret: @market_application.siret, application_mode: :solo)
    .update!(completed_at: Time.current)
end

Then('the solo application block should not show {string}') do |text|
  within('#grouping-solo-application') { expect(page).to have_no_content(/#{Regexp.escape(text)}/i) }
end

Then('I should be on the read-only consultation of the solo application') do
  solo_application = MarketApplication.find_by!(public_market: @public_market, siret: @market_application.siret,
    application_mode: :solo)
  expect(page).to have_current_path(consultation_candidate_market_application_path(solo_application.identifier))
end

When('I click on {string} in the solo application block') do |label|
  within('#grouping-solo-application') { click_link label }
end

Given('the grouping application has its company name filled') do
  company_name = MarketAttribute.find_by!(key: 'company_name')
  MarketAttributeResponse::TextInput.create!(market_application: @market_application, market_attribute: company_name,
    value: { text: 'ACME Corp' })
end

Then('the solo application block should show {string}') do |text|
  within('#grouping-solo-application') { expect(page).to have_content(/#{Regexp.escape(text)}/i) }
end

Given('a co-traitant of the grouping declared the lot {string}') do |lot_name|
  lot = create(:lot, public_market: @public_market, name: lot_name)
  member_application = create(:market_application, public_market: @public_market, application_mode: :groupement,
    siret: VALID_TEST_SIRETS[0])
  create(:market_application_lot, market_application: member_application, lot:)
  grouping = mandataire_grouping
  create(:grouping_member, :co_traitant, grouping:, market_application: member_application, siret: VALID_TEST_SIRETS[0],
    **invitation_sent_attributes)
end

Then('the lots section should not show {string}') do |lot_name|
  within(find('#grouping-dashboard-lots', visible: :all)) { expect(page).not_to have_content(lot_name, wait: false) }
end

Then('the co-traitant declared lots column should show {string}') do |lot_name|
  expect(page).to have_selector('table', text: lot_name)
end

Given('the editor has a working webhook configured') do
  @editor.update!(completion_webhook_url: 'https://editor.example.com/webhook')
  stub_request(:post, @editor.completion_webhook_url).to_return(status: 200, body: 'OK')
end

Then('the grouping should not be submitted') do
  expect(mandataire_grouping.reload).not_to be_submitted
end

Then('the grouping should be submitted') do
  expect(mandataire_grouping.reload).to be_submitted
end

Given('the grouping has been submitted by the mandataire') do
  SubmitGrouping.call!(grouping: mandataire_grouping, submission_mode: :partial)
end

Then('the grouping submission email should have been sent to {string}') do |email|
  subject = I18n.t('grouping_submission_mailer.submitted.subject')
  expect(ActionMailer::Base.deliveries).to include(have_attributes(to: [email], subject:))
end

Given('the grouping composition is already confirmed') do
  @market_application.update!(application_mode: :groupement)
  @market_application.lots = [@lot_works1, @lot_works2, @lot_services1]

  grouping = create(:grouping, public_market: @multi_public_market, mandataire_market_application: @market_application,
    legal_type: :conjoint_mandataire_solidaire)
  create(:grouping_member, :co_traitant, grouping:, siret: VALID_TEST_SIRETS[0], **invitation_sent_attributes)
end

When('I visit the lot selection mode step') do
  visit lot_selection_mode_candidate_market_application_path(@market_application.identifier)
end

Given('the mandataire transmitted its part and submitted the grouping') do
  mandataire_grouping.mandataire_grouping_member.mark_completed!
  mandataire_grouping.submit!(mode: :full)
  mandataire_grouping.update!(sync_status: :sync_completed)
end

Given('the mandataire reopened the grouping') do
  ReopenGrouping.call!(grouping: mandataire_grouping)
end

Given('the co-traitant is editing its application again') do
  grouping_co_traitant.mark_in_progress!
end

Given('the co-traitant transmitted its application again') do
  grouping_co_traitant.mark_completed!
end

Then('the co-traitant {string} should be transmitted') do |siret|
  expect(GroupingMember.find_by!(siret:)).to be_status_transmitted
end
