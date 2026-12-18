# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GroupingFormEditedMailer, type: :mailer do
  let(:public_market) { create(:public_market, :completed, name: 'Marché test informatique') }
  let(:mandataire_application) do
    create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement)
  end
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
  let(:co_traitant_application) do
    create(:market_application, public_market:, siret: '35600000000048', application_mode: :groupement)
  end
  let(:co_traitant) do
    create(:grouping_member, :co_traitant, grouping:, siret: '35600000000048', email: 'contact@menuiseries-loire.fr',
      company_name: 'Menuiseries de Loire SARL', market_application: co_traitant_application)
  end
  let(:mail) { described_class.edited(co_traitant) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    grouping.mandataire_grouping_member.update!(company_name: 'Atlantique Bâtiment SAS')
  end

  it 'sends to the co-traitant email' do
    expect(mail.to).to eq(['contact@menuiseries-loire.fr'])
  end

  it 'uses the edited application subject' do
    expect(mail.subject).to eq('Votre candidature a été modifiée')
  end

  it 'names the mandataire and the market' do
    body = mail.html_part.body.decoded

    expect(body).to include('Atlantique Bâtiment SAS a modifié votre formulaire de candidature')
    expect(body).to include('pour le marché : Marché test informatique.')
  end

  it 'escapes the names coming from the companies' do
    grouping.mandataire_grouping_member.update!(company_name: '<script>alert(1)</script>')

    expect(mail.html_part.body.decoded).not_to include('<script>alert(1)</script>')
  end

  it 'links to the co-traitant form summary' do
    summary_url = "http://example.com/candidate/market_applications/#{co_traitant_application.identifier}/summary"

    expect(mail.html_part.body.decoded).to include(summary_url)
    expect(mail.html_part.body.decoded).to include('Voir mon formulaire')
    expect(mail.text_part.body.decoded).to include(summary_url)
  end

  it 'falls back on the mandataire siret when its company name is unknown' do
    grouping.mandataire_grouping_member.update!(company_name: nil)

    expect(mail.html_part.body.decoded).to include('73282932000074 a modifié')
  end

  describe '#transmitted' do
    let(:transmitted_mail) { described_class.transmitted(co_traitant) }

    it 'tells the co-traitant that the mandataire transmitted their form' do
      expect(transmitted_mail.to).to eq(['contact@menuiseries-loire.fr'])
      expect(transmitted_mail.subject).to eq('Votre formulaire a été complété par le mandataire')
      expect(transmitted_mail.html_part.body.decoded)
        .to include('Atlantique Bâtiment SAS a complété votre formulaire de candidature')
    end

    it 'links to the co-traitant form summary' do
      summary_url = "http://example.com/candidate/market_applications/#{co_traitant_application.identifier}/summary"

      expect(transmitted_mail.html_part.body.decoded).to include(summary_url, 'Voir mon formulaire')
      expect(transmitted_mail.text_part.body.decoded).to include(summary_url)
    end
  end
end
