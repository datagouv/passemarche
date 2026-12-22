# frozen_string_literal: true

def co_traitant_application_for(siret)
  member = GroupingMember.find_by!(siret:)
  member.market_application || create(:market_application, public_market: @public_market, application_mode: :groupement,
    siret:).tap { |application| member.update!(market_application: application, status: :in_progress) }
end

def co_traitant_user_for(siret)
  application = co_traitant_application_for(siret)
  application.user || create(:user).tap { |user| application.update!(user:) }
end

Given('the co-traitant {string} is editing their form') do |siret|
  co_traitant_application_for(siret).lock_edit!(co_traitant_user_for(siret))
end

Given('the mandataire is editing the form of the co-traitant {string}') do |siret|
  co_traitant_application_for(siret).lock_edit!(@market_application.user)
end

Given('the co-traitant {string} has finished their edition') do |siret|
  co_traitant_application_for(siret).unlock_edit!(co_traitant_user_for(siret))
end

Given('I am authenticated as the co-traitant {string}') do |siret|
  user = co_traitant_user_for(siret)
  user.update!(authentication_token_sent_at: Time.current)
  visit verify_candidate_sessions_path(
    token: user.generate_token_for(:magic_link), market_application_id: co_traitant_application_for(siret).identifier
  )
end

Then('the form of the co-traitant {string} should still be locked by the co-traitant') do |siret|
  application = co_traitant_application_for(siret).reload
  expect(application).to be_edit_locked
  expect(application.edit_locked_by_user).to eq(co_traitant_user_for(siret))
end

Then('I should be on the grouping dashboard of the co-traitant {string}') do |siret|
  expect(page).to have_current_path(
    grouping_dashboard_candidate_market_application_path(co_traitant_application_for(siret).identifier), ignore_query: true
  )
end

When('the co-traitant stays inactive for the whole edit session') do
  travel(MarketApplication::EDIT_SESSION_TIMEOUT + 1.minute)
end

Given('the public market asks for a contact text field') do
  create(:market_attribute, :text_input, category_key: 'contact', subcategory_key: 'contact', public_markets: [@public_market])
end

Given('the edit session on the form of the co-traitant {string} is about to end') do |siret|
  co_traitant_application_for(siret).update!(edit_locked_until: 1.minute.from_now)
end

Given('the mandataire takes the form of the co-traitant {string} over') do |siret|
  application = co_traitant_application_for(siret)
  application.unlock_edit!(co_traitant_user_for(siret))
  application.lock_edit!(@market_application.user)
end

When('I type in the form') do
  find('form input[type="text"]', match: :first).send_keys('Saisie en cours')
end

Then('the edit session on the form of the co-traitant {string} should last another 30 minutes') do |siret|
  page.document.synchronize do
    locked_until = co_traitant_application_for(siret).reload.edit_locked_until
    raise Capybara::ExpectationNotMet, 'edit session not extended' unless locked_until > 25.minutes.from_now
  end
end
