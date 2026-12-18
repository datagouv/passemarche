# frozen_string_literal: true

When('I visit the step {string} of my application') do |step|
  visit step_candidate_market_application_path(@market_application.identifier, step)
end

Then('I should see the company banner {string} with SIRET {string}') do |label, siret|
  within('.fr-notice--info') do
    expect(page).to have_content(label)
    expect(page).to have_content("SIRET : #{siret}")
  end
end
