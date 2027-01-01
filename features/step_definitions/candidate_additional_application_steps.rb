# frozen_string_literal: true

ADDITIONAL_APPLICATION_SIRET = '73282932000074'

Given('le candidat {string} a transmis une candidature individuelle') do |email|
  @user = User.find_by(email:) || create(:user, email:)
  @market_application = create(:market_application, :completed, public_market: @public_market,
    siret: ADDITIONAL_APPLICATION_SIRET, user: @user, application_mode: :solo)
  @solo_attributes = @market_application.reload.attributes
end

Given('le candidat {string} est mandataire d\'un groupement') do |email|
  @user = User.find_by(email:) || create(:user, email:)
  @market_application = create(:market_application, public_market: @public_market,
    siret: ADDITIONAL_APPLICATION_SIRET, user: @user, application_mode: :groupement)
  @grouping = create(:grouping, public_market: @public_market, mandataire_market_application: @market_application)
end

When('l\'éditeur recontacte Passe Marché pour le même SIRET sans préciser de mode') do
  post_additional_platform_application(siret: ADDITIONAL_APPLICATION_SIRET)
end

When('l\'éditeur demande une candidature en groupement pour le même SIRET') do
  lot = create(:lot, public_market: @public_market)
  post_additional_platform_application(siret: ADDITIONAL_APPLICATION_SIRET, application_mode: 'groupement', lot_ids: [lot.id])
end

Then('l\'éditeur reçoit l\'adresse de l\'aiguillage') do
  expect(URI.parse(@response_body['application_url']).path)
    .to eq(application_choice_candidate_market_application_path(@market_application.identifier))
end

When('le candidat ouvre l\'adresse reçue et se connecte') do
  application_uri = URI.parse(@response_body['application_url'])
  visit [application_uri.path, application_uri.query].compact.join('?')
  sign_in_candidate_from_current_page
end

When('le candidat ouvre l\'aiguillage et se connecte') do
  visit application_choice_candidate_market_application_path(@market_application.identifier)
  sign_in_candidate_from_current_page
end

Then('le candidat est dans le parcours d\'une nouvelle candidature en groupement') do
  new_application = latest_other_application
  expect(new_application).to be_groupement
  expect(new_application).to be_mandataire_of_grouping
  expect(page).to have_current_path(%r{/candidate/market_applications/#{new_application.identifier}/})
end

Then('le candidat est dans le parcours d\'une nouvelle candidature individuelle') do
  new_application = latest_other_application
  expect(new_application).to be_solo
  expect(page).to have_current_path(%r{/candidate/market_applications/#{new_application.identifier}/})
end

Then('une candidature en groupement distincte est créée, avec l\'entreprise mandataire') do
  expect(@response_status).to eq(201)
  new_application = MarketApplication.find_by!(identifier: @response_body['identifier'])
  expect(new_application).not_to eq(@market_application)
  expect(new_application).to be_mandataire_of_grouping
end

Then('la candidature individuelle reste transmise et intacte') do
  expect(@market_application.reload.attributes).to eq(@solo_attributes)
  expect(@market_application).to be_completed
end

Then('la candidature individuelle est rouverte et le candidat la reprend') do
  expect(@market_application.reload).not_to be_completed
  expect(page).to have_current_path(%r{/candidate/market_applications/#{@market_application.identifier}/})
end

Then('le groupement n\'a pas changé') do
  expect(@grouping.reload.mandataire_market_application).to eq(@market_application)
  expect(@market_application.reload).to be_groupement
end

def post_additional_platform_application(**market_application)
  header 'Authorization', "Bearer #{@previous_token}"
  header 'Content-Type', 'application/json'
  post "/api/v1/public_markets/#{@public_market.identifier}/market_applications",
    { market_application: }.to_json

  @response_status = last_response.status
  @response_body = JSON.parse(last_response.body)
end

def sign_in_candidate_from_current_page
  expect(page).to have_content(I18n.t('candidate.sessions.new.title'))
  @user.update!(authentication_token_sent_at: Time.current)
  visit verify_candidate_sessions_path(token: @user.generate_token_for(:magic_link),
    market_application_id: @market_application.identifier)
end

def latest_other_application
  MarketApplication.where(public_market: @public_market, siret: ADDITIONAL_APPLICATION_SIRET)
    .where.not(id: @market_application.id).order(:created_at).last
end
