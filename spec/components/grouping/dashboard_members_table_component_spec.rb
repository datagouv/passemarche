# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Grouping::DashboardMembersTableComponent, type: :component do
  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  let(:grouping) { create(:grouping) }
  let(:presenter) { Candidate::GroupingDashboardPresenter.new(grouping.mandataire_market_application, grouping:) }

  it 'lists every member with their company, role, status and declared lots' do
    create(:grouping_member, :co_traitant, grouping:, company_name: 'Menuiseries Loire')

    render_inline(described_class.new(presenter:, market_application: grouping.mandataire_market_application))

    expect(page).to have_css('table')
    expect(page).to have_text('Menuiseries Loire')
    expect(page).to have_css('span.fr-badge', text: 'CO-TRAITANT')
  end

  describe 'progress of the applications' do
    let(:public_market) { grouping.public_market }
    let(:co_traitant_application) do
      create(:market_application, public_market:, siret: '80245139600027', application_mode: :groupement)
    end
    let!(:co_traitant) do
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
        siret: co_traitant_application.siret, status: :in_progress)
    end

    before do
      identity_attribute = create(:market_attribute, key: 'company_name', category_key: 'identite_entreprise',
        subcategory_key: 'identification', public_markets: [public_market])
      create(:market_attribute, key: 'exclusion_question', category_key: 'exclusion_criteria',
        subcategory_key: 'exclusion_criteria', public_markets: [public_market])
      MarketAttributeResponse::TextInput.create!(market_application: co_traitant_application,
        market_attribute: identity_attribute, value: { text: 'ACME Corp' })
    end

    it 'counts the completed fields of a member who started, under its status' do
      render_inline(described_class.new(presenter:, market_application: grouping.mandataire_market_application))

      expect(page).to have_css("#grouping_member_row_#{co_traitant.id} td", text: '1/2 champs complétés')
    end

    it 'counts the fields of a member who has logged in but not started yet' do
      co_traitant.update!(status: :to_prepare)

      render_inline(described_class.new(presenter:, market_application: grouping.mandataire_market_application))

      expect(page).to have_css("#grouping_member_row_#{co_traitant.id} td", text: '1/2 champs complétés')
    end

    it 'shows no counter for an invited member' do
      co_traitant.update!(status: :invited)

      render_inline(described_class.new(presenter:, market_application: grouping.mandataire_market_application))

      expect(page).to have_no_text('champs complétés')
    end

    it 'shows no counter for a co-traitant left without any lot' do
      create(:lot, public_market:)
      co_traitant.update!(status: :to_complete, to_complete_reason: :lots_removed, to_complete_at: Time.current,
        lots_removed_at: Time.current)

      render_inline(described_class.new(presenter:, market_application: grouping.mandataire_market_application))

      expect(page).to have_css("#grouping_member_row_#{co_traitant.id} td", text: 'Aucun lot')
      expect(page).to have_no_text('champs complétés')
    end

    it 'shows a co-traitant only its own progress' do
      co_traitant_presenter = Candidate::GroupingDashboardPresenter.new(co_traitant_application, grouping:, current_member: co_traitant)
      grouping.mandataire_grouping_member.update!(status: :in_progress)

      render_inline(described_class.new(presenter: co_traitant_presenter, market_application: co_traitant_application))

      expect(page).to have_css("#grouping_member_row_#{co_traitant.id} td", text: '1/2 champs complétés')
      expect(page).to have_no_css("#grouping_member_row_#{grouping.mandataire_grouping_member.id} td", text: 'champs complétés')
    end
  end

  describe 'badges that may wrap' do
    let(:co_traitant_application) do
      create(:market_application, public_market: grouping.public_market, siret: '80245139600027', application_mode: :groupement)
    end
    let!(:co_traitant) do
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
        siret: co_traitant_application.siret, status: :completed)
    end
    let(:co_traitant_presenter) do
      Candidate::GroupingDashboardPresenter.new(co_traitant_application, grouping:, current_member: co_traitant)
    end

    def unbreakable_parts(row_id, column)
      page.all("##{row_id} td:nth-child(#{column}) .fr-badge .grouping-dashboard-members-table__unbreakable").map(&:text)
    end

    it 'breaks a long status before its last word' do
      render_inline(described_class.new(presenter:, market_application: grouping.mandataire_market_application))

      expect(unbreakable_parts("grouping_member_row_#{co_traitant.id}", 3)).to eq(['Transmis au', 'mandataire'])
    end

    it 'breaks the own role badge between the marker and the role' do
      render_inline(described_class.new(presenter: co_traitant_presenter, market_application: co_traitant_application))

      expect(unbreakable_parts("grouping_member_row_#{co_traitant.id}", 2)).to eq(['VOUS :', 'CO-TRAITANT'])
    end

    it 'keeps a short badge in one piece' do
      co_traitant.update!(status: :in_progress)

      render_inline(described_class.new(presenter:, market_application: grouping.mandataire_market_application))

      expect(page.find("#grouping_member_row_#{co_traitant.id} td:nth-child(3) .fr-badge").text.strip).to eq('En cours')
      expect(unbreakable_parts("grouping_member_row_#{co_traitant.id}", 3)).to be_empty
    end
  end

  it 'gives each member row a stable id for targeted updates' do
    member = create(:grouping_member, :co_traitant, grouping:)

    render_inline(described_class.new(presenter:, market_application: grouping.mandataire_market_application))

    expect(page).to have_css("tr#grouping_member_row_#{member.id}")
  end
end
