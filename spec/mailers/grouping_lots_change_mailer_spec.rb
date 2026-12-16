# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GroupingLotsChangeMailer, type: :mailer do
  let(:public_market) { create(:public_market, :completed, :multi_type, name: 'Rénovation du gymnase') }
  let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
  let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
  let(:legal_type) { :conjoint }
  let(:mandataire_application) do
    create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement)
  end
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type:) }
  let(:co_traitant_application) do
    create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
  end
  let(:co_traitant) do
    create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
      siret: co_traitant_application.siret, email: 'contact@menuiseries-loire.fr')
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    grouping.mandataire_grouping_member.update!(company_name: 'Atlantique Bâtiment')
  end

  def html_body(mail) = mail.html_part.body.decoded
  def text_body(mail) = mail.text_part.body.decoded

  describe 'a lot removed while the co-traitant keeps lots (M1)' do
    let(:mail) { described_class.changed(co_traitant, 'lots_removed', [works_lot.id]) }

    it 'sends to the co-traitant' do
      expect(mail.to).to eq(['contact@menuiseries-loire.fr'])
    end

    it 'uses the lots change subject' do
      expect(mail.subject).to eq('Les lots de votre groupement ont été modifiés')
    end

    it 'names the mandataire, the removed lot and the market' do
      expect(text_body(mail)).to include(
        "Atlantique Bâtiment a retiré le lot #{works_lot.position} – Gros œuvre du groupement pour le marché : Rénovation du gymnase."
      )
    end

    it 'has no button' do
      expect(html_body(mail)).not_to include('fr-btn')
      expect(text_body(mail)).not_to include('http')
    end
  end

  describe 'a typology leaving the application (M1 bis)' do
    let(:mail) { described_class.changed(co_traitant, 'typology_removed', [services_lot.id]) }

    it 'tells the co-traitant its application is truncated' do
      expect(text_body(mail)).to include('Votre candidature est tronquée')
    end
  end

  describe 'the co-traitant left without lot (M2)' do
    let(:mail) { described_class.changed(co_traitant, 'no_lot_left', [works_lot.id]) }

    it 'asks for an action' do
      expect(mail.subject).to eq('Action requise : choisissez un nouveau lot')
    end

    it 'links to the lot selection of the co-traitant' do
      expect(html_body(mail)).to include('Choisir mes lots')
      expect(html_body(mail)).to include(lot_selection_candidate_market_application_url(co_traitant_application.identifier))
    end
  end

  describe 'several lots at once' do
    let(:mail) { described_class.changed(co_traitant, 'lots_removed', [works_lot.id, services_lot.id]) }

    it 'names every lot in a single email' do
      expect(text_body(mail)).to include("a retiré les lots #{works_lot.position} – Gros œuvre et #{services_lot.position} – Prestations SI")
    end
  end

  describe 'a lot added to a conjoint grouping (M3)' do
    let(:mail) { described_class.changed(co_traitant, 'lot_added', [services_lot.id]) }

    it 'invites the co-traitant to look at the lots' do
      expect(mail.subject).to eq('Un lot a été ajouté à votre groupement')
      expect(html_body(mail)).to include('Voir les lots')
    end

    it 'opens the lot selection where the new lot can be ticked' do
      expect(html_body(mail)).to include(lot_selection_candidate_market_application_url(co_traitant_application.identifier, edit: 1))
    end

    context 'when the co-traitant has not joined yet' do
      let(:co_traitant) do
        create(:grouping_member, :co_traitant, grouping:, invitation_token: 'invitation-token-123',
          invitation_token_created_at: Time.current)
      end

      it 'links to the invitation' do
        expect(html_body(mail)).to include(candidate_grouping_invitation_url('invitation-token-123'))
      end
    end
  end

  context 'with a solidaire grouping' do
    let(:legal_type) { :solidaire }

    describe 'a lot of a new typology (M4)' do
      let(:mail) { described_class.changed(co_traitant, 'new_typology', [services_lot.id]) }

      it 'names the typology and links to the dashboard' do
        expect(mail.subject).to eq('Action requise : complétez votre candidature')
        expect(text_body(mail)).to include('de type Services')
        expect(html_body(mail)).to include(grouping_dashboard_candidate_market_application_url(co_traitant_application.identifier))
      end
    end

    describe 'a lot of a known typology (M4 bis)' do
      let(:mail) { described_class.changed(co_traitant, 'lot_added', [works_lot.id]) }

      it 'says the lot is now part of the application, without button' do
        expect(text_body(mail)).to include('Ce lot fait désormais partie de votre candidature.')
        expect(html_body(mail)).not_to include('fr-btn')
      end
    end
  end
end
