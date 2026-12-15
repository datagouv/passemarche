# frozen_string_literal: true

require 'rails_helper'

RSpec.describe NotifyCoTraitantOfMandataireEditJob do
  let(:public_market) { create(:public_market, :completed) }
  let(:grouping) { create(:grouping, public_market:) }
  let(:market_application) do
    create(:market_application, public_market:, siret: '13002526500013', application_mode: :groupement)
  end
  let(:member) do
    create(:grouping_member, :co_traitant, grouping:, siret: '13002526500013', market_application:, status: :completed)
  end

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  it 'notifies the co_traitant once the mandataire stopped editing for the whole session timeout' do
    member.update_column(:mandataire_edited_at, 31.minutes.ago)

    expect { described_class.perform_now(member.id) }.to have_enqueued_mail(GroupingFormEditedMailer, :edited)
    expect(member.reload.mandataire_edited_at).to be_nil
  end

  it 'leaves the notification to a later job while the mandataire keeps editing' do
    member.update_column(:mandataire_edited_at, 5.minutes.ago)

    expect { described_class.perform_now(member.id) }.not_to have_enqueued_mail(GroupingFormEditedMailer)
    expect(member.reload.mandataire_edited_at).to be_present
  end

  it 'does nothing once the edits have already been notified or forgotten' do
    expect { described_class.perform_now(member.id) }.not_to have_enqueued_mail(GroupingFormEditedMailer)
  end

  it 'does nothing when the member has been removed meanwhile' do
    expect { described_class.perform_now(0) }.not_to raise_error
  end
end
