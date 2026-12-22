# frozen_string_literal: true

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
