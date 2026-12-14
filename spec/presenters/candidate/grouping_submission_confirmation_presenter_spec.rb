# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::GroupingSubmissionConfirmationPresenter do
  let(:public_market) { create(:public_market, :completed) }
  let(:grouping) { create(:grouping, public_market:, submitted_at: Time.current, submission_mode: :full) }
  let(:presenter) { described_class.new(grouping) }

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  def attach_attestation
    grouping.attestation.attach(io: StringIO.new('%PDF-1.4'), filename: 'attestation.pdf', content_type: 'application/pdf')
  end

  context 'with a first submission' do
    it 'announces the submission and that the co-traitants are notified' do
      expect(presenter.title).to eq('La candidature a été transmise !')
      expect(presenter.lead_sentences).to eq([I18n.t('candidate.grouping_submissions.confirmation.body')])
      expect(presenter.co_traitants_sentence).to include('Les co-traitants ont également été informés')
    end

    it 'offers the attestation once attached' do
      attach_attestation

      expect(presenter.lead_sentences.last).to include('Vous pouvez télécharger votre attestation')
      expect(presenter.attestation).to be_attached
    end
  end

  context 'with a new submission after a reopening' do
    before { grouping.update!(last_submitted_at: Time.zone.local(2026, 4, 8, 10)) }

    it 'says it replaces the previous submission and that the co-traitants are locked again' do
      expect(presenter.title).to eq('La nouvelle candidature a été transmise !')
      expect(presenter.lead_sentences.first).to eq('Elle remplace celle du 08/04/2026.')
      expect(presenter.co_traitants_sentence).to eq('Vos co-traitants sont prévenus et ne peuvent plus modifier leur candidature.')
    end

    it 'only says the previous attestation is gone when a new one is attached' do
      expect(presenter.lead_sentences.join(' ')).not_to include('L’ancienne n’est plus disponible')

      attach_attestation

      expect(presenter.lead_sentences.last).to eq(
        'Téléchargez la nouvelle attestation, qui vous servira de preuve de dépôt. L’ancienne n’est plus disponible.'
      )
    end
  end

  it 'names the failed delivery' do
    grouping.update!(sync_status: :sync_failed)

    expect(presenter.title).to eq("La transmission à l'acheteur a échoué")
  end
end
