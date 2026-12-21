# frozen_string_literal: true

Then('I should see {string}') do |text|
  expect(page).to have_content(text, normalize_ws: true)
end

Then('I should not see {string}') do |text|
  expect(page).not_to have_content(text)
end
