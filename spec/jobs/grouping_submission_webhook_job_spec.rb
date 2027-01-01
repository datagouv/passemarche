# frozen_string_literal: true

require 'rails_helper'
require 'webmock/rspec'

RSpec.describe GroupingSubmissionWebhookJob, type: :job do
  let(:editor) { create(:editor, completion_webhook_url: 'https://example.com/webhook') }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:grouping) { create(:grouping, public_market:) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    WebMock.enable!
    stub_request(:post, editor.completion_webhook_url).to_return(status: 200, body: 'OK')

    grouping.mandataire_grouping_member.update!(status: :completed, company_name: 'ACME')
    create(:grouping_member, :co_traitant, grouping:, status: :completed, company_name: 'CO ACME')
    grouping.submit!(mode: :full)
  end

  after do
    WebMock.disable!
    WebMock.reset!
  end

  describe '#perform' do
    it 'processes the webhook sync successfully' do
      described_class.perform_now(grouping.id)

      expect(grouping.reload.sync_status).to eq('sync_completed')
    end

    it 'records that the platform holds the part of every transmitted member' do
      described_class.perform_now(grouping.id)

      expect(grouping.reload.grouping_members.map(&:transmitted_at)).to all(eq(grouping.submitted_at))
    end

    it 'makes webhook request with correct event and mode' do
      described_class.perform_now(grouping.id)

      expect(WebMock).to have_requested(:post, editor.completion_webhook_url)
        .with(body: hash_including('event' => 'grouping.submitted', 'submission_mode' => 'full'))
    end

    it 'includes every member, mandataire included, in the payload' do
      described_class.perform_now(grouping.id)

      expect(WebMock).to have_requested(:post, editor.completion_webhook_url)
        .with { |request|
          payload = JSON.parse(request.body)
          roles = payload.dig('grouping', 'members').pluck('role')
          expect(roles).to contain_exactly('mandataire', 'co_traitant')
        }
    end

    it 'sends the members transmitted at submission as completed' do
      described_class.perform_now(grouping.id)

      expect(WebMock).to have_requested(:post, editor.completion_webhook_url)
        .with { |request|
          statuses = JSON.parse(request.body).dig('grouping', 'members').pluck('status')
          expect(statuses).to all(eq('completed'))
        }
    end

    it 'sends a member to complete as in progress, keeping the statuses known by the editors' do
      grouping.grouping_members.co_traitant.first.update!(status: :to_complete)

      described_class.perform_now(grouping.id)

      expect(WebMock).to have_requested(:post, editor.completion_webhook_url)
        .with { |request|
          statuses = JSON.parse(request.body).dig('grouping', 'members').pluck('status')
          expect(statuses).to contain_exactly('completed', 'in_progress')
        }
    end

    context 'when webhook delivery fails' do
      before { stub_request(:post, editor.completion_webhook_url).to_return(status: 500, body: 'Internal Server Error') }

      it 'keeps sync status as processing (will retry)' do
        described_class.perform_now(grouping.id)

        expect(grouping.reload.sync_status).to eq('sync_processing')
      end

      it 'does not record that the platform holds the part of the members' do
        described_class.perform_now(grouping.id)

        expect(grouping.reload.grouping_members.map(&:transmitted_at)).to all(be_nil)
      end
    end

    context 'when grouping is already sync completed' do
      before { grouping.update!(sync_status: :sync_completed) }

      it 'does not perform sync' do
        described_class.perform_now(grouping.id)

        expect(WebMock).not_to have_requested(:post, editor.completion_webhook_url)
      end
    end

    it 'avoids N+1 queries by eager loading members, applications and lots' do
      create(:grouping_member, :co_traitant, grouping:, status: :completed, company_name: 'CO ACME 2')

      per_member_query_patterns = [
        /SELECT "market_applications"\.\* FROM "market_applications" WHERE "market_applications"\."id" = \$1/,
        /SELECT "lots"\.\* FROM "lots" INNER JOIN "market_application_lots"/
      ]
      occurrences = Hash.new(0)

      counter = lambda { |_name, _started, _finished, _id, payload|
        sql = payload[:sql]
        per_member_query_patterns.each { |pattern| occurrences[pattern] += 1 if sql.match?(pattern) }
      }

      ActiveSupport::Notifications.subscribed(counter, 'sql.active_record') do
        described_class.perform_now(grouping.id)
      end

      expect(occurrences.values).to all(be <= 1)
    end
  end

  describe '#perform with a solidaire grouping' do
    let(:co_traitant_application) { create(:market_application, public_market:, siret: '39822709000032') }
    let(:scope_lots) { create_list(:lot, 2, public_market:) }

    before do
      grouping.update!(legal_type: :solidaire)
      grouping.mandataire_market_application.lots << scope_lots
      co_traitant_application.lots << scope_lots.first
      create(:grouping_member, :co_traitant, grouping:, status: :completed, company_name: 'SOLIDAIRE',
        market_application: co_traitant_application)
    end

    it 'declares only the lots of the co_traitant, as in conjoint' do
      described_class.perform_now(grouping.id)

      expect(WebMock).to have_requested(:post, editor.completion_webhook_url)
        .with { |request|
          payload = JSON.parse(request.body)
          member = payload.dig('grouping', 'members').find { |m| m['company_name'] == 'SOLIDAIRE' }
          expect(member.dig('market_application', 'selected_lots').pluck('id')).to eq([scope_lots.first.id])
        }
    end

    it 'does not reload the lots for each co_traitant' do
      create(:grouping_member, :co_traitant, grouping:, status: :completed, company_name: 'SOLIDAIRE 2',
        market_application: create(:market_application, public_market:, siret: '41816609600069'))
      lazy_lots_queries = 0

      counter = lambda { |_name, _started, _finished, _id, payload|
        lazy_lots_queries += 1 if payload[:sql].include?('SELECT "lots".* FROM "lots" INNER JOIN "market_application_lots"')
      }

      ActiveSupport::Notifications.subscribed(counter, 'sql.active_record') do
        described_class.perform_now(grouping.id)
      end

      expect(lazy_lots_queries).to eq(0)
    end
  end

  describe '#perform with an incomplete member application' do
    let(:incomplete_application) { create(:market_application, public_market:, siret: '39822709000032') }

    before do
      grouping.mandataire_market_application.complete!
      create(:grouping_member, :co_traitant, grouping:, status: :in_progress, company_name: 'CO ACME 2',
        market_application: incomplete_application)
    end

    it 'omits attestation and documents package URLs for the incomplete member' do
      described_class.perform_now(grouping.id)

      expect(WebMock).to have_requested(:post, editor.completion_webhook_url)
        .with { |request|
          payload = JSON.parse(request.body)
          member = payload.dig('grouping', 'members')
            .find { |m| m.dig('market_application', 'identifier') == incomplete_application.identifier }
          expect(member['market_application']['attestation_url']).to be_nil
          expect(member['market_application']['documents_package_url']).to be_nil
        }
    end

    it 'still includes attestation and documents package URLs for completed members' do
      described_class.perform_now(grouping.id)

      expect(WebMock).to have_requested(:post, editor.completion_webhook_url)
        .with { |request|
          payload = JSON.parse(request.body)
          member = payload.dig('grouping', 'members').find { |m| m['company_name'] == 'ACME' }
          expect(member['market_application']['attestation_url']).to be_present
          expect(member['market_application']['documents_package_url']).to be_present
        }
    end
  end
end
