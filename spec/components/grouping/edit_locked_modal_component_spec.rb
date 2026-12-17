# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Grouping::EditLockedModalComponent, type: :component do
  let(:grouping) { create(:grouping) }
  let(:mandataire_application) { grouping.mandataire_market_application }
  let(:co_traitant_application) do
    create(:market_application, public_market: grouping.public_market, siret: '80245139600021', application_mode: :groupement)
  end
  let(:member) do
    create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', market_application: co_traitant_application,
      status: :in_progress)
  end

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  def render_modal(dashboard_application:)
    render_inline(described_class.new(member:, dashboard_application:, market_with_lots: false))
  end

  it 'opens by itself and explains why the form cannot be edited now' do
    render_modal(dashboard_application: mandataire_application)

    expect(page).to have_css("dialog#edit-locked-modal[data-controller='modal']", visible: :all)
    expect(page).to have_css('dialog#edit-locked-modal h1', text: 'Une modification est déjà en cours', visible: :all)
    expect(page).to have_text('une seule personne peut la modifier à la fois')
  end

  it 'offers to read the form of the co_traitant' do
    render_modal(dashboard_application: mandataire_application)

    expect(page).to have_link('Consulter en lecture seule',
      href: "/candidate/market_applications/#{co_traitant_application.identifier}/consultation")
  end

  it 'lets the mandataire try again through the edition entry point' do
    render_modal(dashboard_application: mandataire_application)

    expect(page).to have_css(
      "form[method='post'][action='/candidate/market_applications/#{mandataire_application.identifier}/suivi/co_traitants/#{member.id}/edition']"
    )
    expect(page).to have_button('Réessayer')
  end

  it 'lets the co_traitant try again on their own form' do
    render_modal(dashboard_application: co_traitant_application)

    expect(page).to have_link('Réessayer',
      href: "/candidate/market_applications/#{co_traitant_application.identifier}/market_information")
  end
end
