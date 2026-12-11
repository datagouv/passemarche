# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GroupingReopeningMailer, type: :mailer do
  let(:public_market) { create(:public_market, :completed, name: 'Rénovation du gymnase') }
  let(:grouping) { create(:grouping, public_market:) }
  let(:co_traitant) { create(:grouping_member, :co_traitant, grouping:, email: 'contact@menuiseries-loire.fr') }
  let(:mail) { described_class.reopened(co_traitant) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    grouping.mandataire_grouping_member.update!(company_name: 'Atlantique Bâtiment')
  end

  it 'tells the co-traitant that its application can be edited again' do
    expect(mail.to).to eq(['contact@menuiseries-loire.fr'])
    expect(mail.subject).to eq('Votre candidature peut à nouveau être modifiée')
    expect(mail.text_part.body.decoded)
      .to include('Atlantique Bâtiment a rouvert la candidature du groupement pour le marché : Rénovation du gymnase.')
  end

  it 'has no button' do
    expect(mail.html_part.body.decoded).not_to include('fr-btn')
  end
end
