# frozen_string_literal: true

def market_information_lots_named(*lot_names)
  lot_names.map { |name| @public_market.lots.find_by!(name:) }
end

def expect_market_information_badges(container, lots)
  within(container) do
    expect(page).to have_css('.fr-badge', count: lots.size)
    lots.each do |lot|
      label = MarketApplicationPresenter.new(@market_application).lot_display_label(lot)
      expect(page).to have_css('.fr-badge', exact_text: label)
    end
  end
end

def expect_market_information_application_lots(lots)
  expect(page).to have_content(I18n.t('candidate.market_information_lots.application_title', count: lots.size))
  expect_market_information_badges('.market-information-lots__application', lots)
  within('.market-information-lots__application') do
    expect(page).to have_css('.market-information-lots__lot-name', count: lots.size)
    lots.each { |lot| expect(page).to have_css('.market-information-lots__lot-name', exact_text: lot.name) }
  end
end

Given('the application applies alone to the lots {string} and {string}') do |first_lot_name, second_lot_name|
  @market_application.update!(application_mode: :solo, lots: market_information_lots_named(first_lot_name, second_lot_name))
end

Given('the co-traitant applies to the lot {string}') do |lot_name|
  @co_traitant_application.lots << market_information_lots_named(lot_name)
end

Then('the market information page should list every lot of the consultation') do
  lots = @public_market.lots.to_a
  expect(page).to have_content(I18n.t('candidate.market_information_lots.consultation_title', count: lots.size))
  expect_market_information_badges('.market-information-lots__consultation', lots)
end

Then('the market information page should highlight the lots {string} and {string} with their names') do |first_lot_name, second_lot_name|
  expect_market_information_application_lots(market_information_lots_named(first_lot_name, second_lot_name))
end

Then('the market information page should highlight the lot {string} with its name') do |lot_name|
  expect_market_information_application_lots(market_information_lots_named(lot_name))
end
