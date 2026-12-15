# frozen_string_literal: true

FactoryBot.define do
  factory :market_application_access, class: 'MarketApplicationAccess' do
    skip_create

    user { build(:user) }
    market_application { build(:market_application) }
    role { :own }

    trait :delegated do
      role { :delegated }
    end

    initialize_with { new(user:, market_application:, role:) }
  end
end
