# frozen_string_literal: true

Given('an editor exists') do
  @editor = create(:editor)
end

Given('a public market with optional market attributes exists') do
  @public_market = create(:public_market, :completed, editor: @editor)

  create(:market_attribute,
    key: 'mandatory_field',
    mandatory: true,
    category_key: 'identite_entreprise',
    subcategory_key: 'identification',
    public_markets: [@public_market])

  create(:market_attribute,
    key: 'optional_field',
    mandatory: false,
    category_key: 'identite_entreprise',
    subcategory_key: 'identification',
    public_markets: [@public_market])
end

Given('a public market with only mandatory market attributes exists') do
  @public_market = create(:public_market, :completed, editor: @editor)

  create(:market_attribute,
    key: 'mandatory_field_1',
    mandatory: true,
    category_key: 'identite_entreprise',
    subcategory_key: 'identification',
    public_markets: [@public_market])

  create(:market_attribute,
    key: 'mandatory_field_2',
    mandatory: true,
    category_key: 'identite_entreprise',
    subcategory_key: 'identification',
    public_markets: [@public_market])
end

Given('a market application exists for this market') do
  @market_application = create(:market_application,
    public_market: @public_market,
    siret: '73282932000074')
  authenticate_as_candidate_for(@market_application)
end

When('I visit the candidate summary page') do
  visit "/candidate/market_applications/#{@market_application.identifier}/summary"
end

Then('I should see the buyer additional info banner') do
  expect(page).to have_content(
    I18n.t('candidate.market_applications.summary.buyer_additional_info_banner')
  )
end

Then('I should not see the buyer additional info banner') do
  expect(page).not_to have_content(
    I18n.t('candidate.market_applications.summary.buyer_additional_info_banner')
  )
end

Given('a public market with motifs exclusion attributes exists') do
  @public_market = create(:public_market, :completed, editor: @editor)

  create(:market_attribute,
    key: 'motifs_exclusion_field',
    mandatory: true,
    category_key: 'motifs_exclusion',
    subcategory_key: 'motifs_exclusion_fiscales',
    public_markets: [@public_market])
end

Given('a market application exists with attestation not confirmed') do
  @market_application = create(:market_application,
    public_market: @public_market,
    siret: '73282932000074',
    attests_no_exclusion_motifs: false)
  authenticate_as_candidate_for(@market_application)
end

Given('a market application exists with attestation confirmed') do
  @market_application = create(:market_application,
    public_market: @public_market,
    siret: '73282932000074',
    attests_no_exclusion_motifs: true)
  authenticate_as_candidate_for(@market_application)
end

Then('I should see the exclusion motifs warning banner') do
  expect(page).to have_content(
    I18n.t('buyer.attestations.motifs_exclusion.candidate_attestation_not_confirmed_notice')
  )
end

Then('I should not see the exclusion motifs warning banner') do
  expect(page).not_to have_content(
    I18n.t('buyer.attestations.motifs_exclusion.candidate_attestation_not_confirmed_notice')
  )
end

Given('a public market with mandatory motifs exclusion attributes exists') do
  @public_market = create(:public_market, :completed, editor: @editor)

  @motifs_attr = create(:market_attribute,
    key: 'motifs_exclusion_mandatory_document',
    mandatory: true,
    category_key: 'motifs_exclusion',
    subcategory_key: 'motifs_exclusion_fiscales',
    input_type: :file_upload,
    public_markets: [@public_market])
end

Given('a market application exists without motifs exclusion data') do
  @market_application = create(:market_application,
    public_market: @public_market,
    siret: '73282932000074')
  authenticate_as_candidate_for(@market_application)
end

Given('a market application exists with motifs exclusion data filled') do
  @market_application = create(:market_application,
    public_market: @public_market,
    siret: '73282932000074')
  authenticate_as_candidate_for(@market_application)

  response = MarketAttributeResponse::FileUpload.create!(
    market_application: @market_application,
    market_attribute: @motifs_attr
  )
  response.documents.attach(
    io: StringIO.new('test content'),
    filename: 'attestation.pdf',
    content_type: 'application/pdf'
  )
end

Then('I should see the missing mandatory motifs exclusion banner') do
  expect(page).to have_content(
    I18n.t('candidate.market_applications.summary.missing_mandatory_motifs_exclusion_banner')
  )
end

Then('I should not see the missing mandatory motifs exclusion banner') do
  expect(page).not_to have_content(
    I18n.t('candidate.market_applications.summary.missing_mandatory_motifs_exclusion_banner')
  )
end

Then('I should see the submission disclaimer') do
  expect(page).to have_content(
    I18n.t('candidate.market_applications.summary.submission_disclaimer')
  )
end

Given('every field of the market application is filled') do
  @public_market.market_attributes.each do |market_attribute|
    MarketAttributeResponse::TextInput.create!(market_application: @market_application, market_attribute:,
      value: { text: 'Renseigné' })
  end
end

Given('the market also asks for the workforce, left empty by the candidate') do
  market_attribute = create(:market_attribute, :effectifs_moyens_annuels, mandatory: true,
    category_key: 'identite_entreprise', subcategory_key: 'identification', public_markets: [@public_market])
  empty_year = { 'year' => nil, 'average_staff' => nil, 'management_staff' => nil }
  MarketAttributeResponse::CapaciteEconomiqueFinanciereEffectifsMoyensAnnuels.create!(
    market_application: @market_application, market_attribute:,
    value: { 'year_1' => empty_year, 'year_2' => empty_year, 'year_3' => empty_year }
  )
end

Given('the market also asks for the people involved, presented with the file {string} only') do |filename|
  market_attribute = create(:market_attribute, :presentation_intervenants, mandatory: true,
    category_key: 'identite_entreprise', subcategory_key: 'identification', public_markets: [@public_market])
  response = MarketAttributeResponse::PresentationIntervenants.new(
    market_application: @market_application, market_attribute:, value: {}
  )
  response.documents.attach(io: StringIO.new('cv'), filename:, content_type: 'application/pdf')
  response.save!
end

Given('the market also asks for the turnover, for which the API found no fiscal year') do
  market_attribute = create(:market_attribute, :chiffre_affaires, mandatory: true,
    category_key: 'identite_entreprise', subcategory_key: 'identification', public_markets: [@public_market])
  empty_year = { 'turnover' => nil, 'market_percentage' => nil, 'fiscal_year_end' => nil }
  MarketAttributeResponse::CapaciteEconomiqueFinanciereChiffreAffairesGlobalAnnuel.create!(
    market_application: @market_application, market_attribute:, source: :auto,
    value: { 'year_1' => empty_year, 'year_2' => empty_year, 'year_3' => empty_year, '_api_fields' => {} }
  )
end

Then('I should see the fields to complete banner') do
  expect(page).to have_content(I18n.t('candidate.market_applications.summary.fields_to_complete_banner'))
end

Then('I should not see the fields to complete banner') do
  expect(page).to have_no_content(I18n.t('candidate.market_applications.summary.fields_to_complete_banner'))
end
