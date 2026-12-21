# frozen_string_literal: true

Given("the completed market requires a mandatory motif d'exclusion for works only") do
  works_motif = FactoryBot.create(:market_attribute, :mandatory,
    key: 'works_only_mandatory_motif',
    category_key: 'motifs_exclusion',
    subcategory_key: 'test_motifs_subcategory',
    market_types: [MarketType.find_by!(code: 'works')])
  @completed_market.add_market_attributes([works_motif])
end

Then('the scope legend explains the {string} badge') do |scope|
  within('.scope-legend') do
    expect(page).to have_content(I18n.t('shared.scope_legend.title'))
    expect(page).to have_css('.scope-legend__explanation', text: I18n.t("shared.scope_legend.explanations.#{scope}"))
  end
end

Then('the scope legend does not explain the {string} badge') do |scope|
  within('.scope-legend') do
    expect(page).to have_no_css('.scope-legend__explanation', text: I18n.t("shared.scope_legend.explanations.#{scope}"))
  end
end

Then('there is no scope legend') do
  expect(page).to have_no_css('.scope-legend')
end
