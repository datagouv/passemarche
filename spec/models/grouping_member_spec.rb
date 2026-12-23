# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GroupingMember, type: :model do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:grouping) { create(:grouping, public_market:) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
  end

  describe 'siret normalization' do
    it 'stores the siret without surrounding whitespace' do
      member = create(:grouping_member, :co_traitant, grouping:, siret: ' 35600000000048 ')

      expect(member.reload.siret).to eq('35600000000048')
    end
  end

  describe 'default status' do
    it 'starts as invited' do
      member = create(:grouping_member, :co_traitant, grouping:)
      expect(member).to be_status_invited
    end
  end

  describe 'mandataire uniqueness within a grouping' do
    it 'refuses a second mandataire on the same grouping' do
      duplicate = build(:grouping_member, :mandataire, grouping:)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:grouping_id]).to be_present
    end

    it 'allows several co_traitant members on the same grouping' do
      create(:grouping_member, :co_traitant, grouping:)
      second = build(:grouping_member, :co_traitant, grouping:)

      expect(second).to be_valid
    end

    it 'is enforced at the database level even if the Ruby validation is bypassed (race condition safety net)' do
      duplicate = build(:grouping_member, :mandataire, grouping:, public_market:)

      expect { duplicate.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe 'mandataire uniqueness across the market' do
    it 'refuses a second grouping mandataire with the same siret on the same market' do
      mandataire_siret = grouping.mandataire_grouping_member.siret
      other_application = create(:market_application, public_market:, siret: mandataire_siret, application_mode: :groupement)
      other_grouping = create(:grouping, public_market:, skip_mandataire: true)
      duplicate = build(:grouping_member, :mandataire, grouping: other_grouping, public_market:,
        siret: mandataire_siret, market_application: other_application)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:siret]).to be_present
    end

    it 'allows a co_traitant siret to become mandataire of another grouping on the same market' do
      co_traitant_siret = '35600000000048'
      create(:grouping_member, :co_traitant, grouping:, siret: co_traitant_siret)

      other_application = create(:market_application, public_market:, siret: co_traitant_siret, application_mode: :groupement)
      other_grouping = create(:grouping, public_market:, skip_mandataire: true)
      new_mandataire = build(:grouping_member, :mandataire, grouping: other_grouping, public_market:,
        siret: co_traitant_siret, market_application: other_application)

      expect(new_mandataire).to be_valid
    end

    it 'allows a co_traitant siret to also apply solo on the same market' do
      co_traitant_siret = '35600000000048'
      create(:grouping_member, :co_traitant, grouping:, siret: co_traitant_siret)

      solo_application = build(:market_application, public_market:, siret: co_traitant_siret, application_mode: :solo)

      expect(solo_application).to be_valid
    end
  end

  describe 'market_application' do
    it 'can be blank until the co-traitant has joined' do
      member = build(:grouping_member, :co_traitant, grouping:, market_application: nil)
      expect(member).to be_valid
    end

    it 'is required for the mandataire, who always has an application from the start' do
      member = build(:grouping_member, :mandataire, grouping:, market_application: nil)

      expect(member).not_to be_valid
      expect(member.errors[:market_application]).to be_present
    end
  end

  describe 'email' do
    it 'is required for a co_traitant' do
      member = build(:grouping_member, :co_traitant, grouping:, email: nil)
      expect(member).not_to be_valid
      expect(member.errors[:email]).to be_present
    end

    it 'is not required for the mandataire' do
      member = grouping.mandataire_grouping_member
      member.email = nil

      expect(member).to be_valid
    end
  end

  describe '#status' do
    it 'moves from invited to to_prepare to in_progress to completed' do
      member = create(:grouping_member, :co_traitant, grouping:)

      member.status_to_prepare!
      expect(member).to be_status_to_prepare

      member.status_in_progress!
      expect(member).to be_status_in_progress

      member.status_completed!
      expect(member).to be_status_completed
    end
  end

  describe 'siret' do
    it 'rejects a co_traitant siret equal to the mandataire siret' do
      member = build(:grouping_member, :co_traitant, grouping:, siret: grouping.mandataire_grouping_member.siret)

      expect(member).not_to be_valid
      expect(member.errors[:siret]).to be_present
    end

    it 'allows the mandataire own member to have the mandataire siret' do
      expect(grouping.mandataire_grouping_member).to be_valid
    end

    it 'is enforced unique within a grouping at the database level' do
      create(:grouping_member, :co_traitant, grouping:, siret: '80245139600027')
      duplicate = build(:grouping_member, :co_traitant, grouping:, siret: '80245139600027')

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:siret]).to be_present
    end
  end

  describe 'company name resolution' do
    it 'enqueues a job to resolve the company name of a co_traitant on creation' do
      grouping
      expect { create(:grouping_member, :co_traitant, grouping:) }
        .to have_enqueued_job(ResolveGroupingMemberCompanyNameJob)
    end

    it 'does not enqueue a job for the mandataire, resolved separately by the composition step' do
      expect { grouping }.not_to have_enqueued_job(ResolveGroupingMemberCompanyNameJob)
    end
  end

  describe '#invitation_sent?' do
    it 'is false when the invitation has not been sent yet' do
      member = build(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: nil)
      expect(member.invitation_sent?).to be false
    end

    it 'is true once the invitation has been sent' do
      member = build(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: Time.current)
      expect(member.invitation_sent?).to be true
    end
  end

  describe '#mark_connected!' do
    it 'moves an invited member to to_prepare' do
      member = create(:grouping_member, :co_traitant, grouping:)

      member.mark_connected!

      expect(member).to be_status_to_prepare
    end

    it 'does not move back a member already further along' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :in_progress)

      member.mark_connected!

      expect(member).to be_status_in_progress
    end
  end

  describe '#mark_in_progress!' do
    it 'moves a to_prepare member to in_progress' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :to_prepare)

      member.mark_in_progress!

      expect(member).to be_status_in_progress
    end

    it 'moves a completed member back to in_progress when they edit their transmitted form' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      member.mark_in_progress!

      expect(member).to be_status_in_progress
    end

    it 'moves an invited member to in_progress' do
      member = create(:grouping_member, :co_traitant, grouping:)

      member.mark_in_progress!

      expect(member).to be_status_in_progress
    end
  end

  describe '#with_edit_lock' do
    let(:member) { create(:grouping_member, :co_traitant, grouping:, status: :completed) }

    it 'moves the member back to in_progress and runs the edit' do
      edited = false

      result = member.with_edit_lock(by_mandataire: false) { edited = true }

      expect(result).to be true
      expect(edited).to be true
      expect(member.reload).to be_status_in_progress
    end

    it 'refuses the edit once the grouping has been submitted' do
      member
      grouping.update!(submitted_at: Time.current)
      edited = false

      result = member.with_edit_lock(by_mandataire: false) { edited = true }

      expect(result).to be false
      expect(edited).to be false
      expect(member.reload).to be_status_completed
    end

    it 'keeps a member who has not started to prepare when the edit does not start its part' do
      member.update!(status: :to_prepare)

      result = member.with_edit_lock(by_mandataire: false, starts_part: false) { true }

      expect(result).to be true
      expect(member.reload).to be_status_to_prepare
    end

    it 'moves a started member back to in_progress even when the edit does not start its part' do
      member.with_edit_lock(by_mandataire: false, starts_part: false) { true }

      expect(member.reload).to be_status_in_progress
    end

    it 'rolls back the status change when the edit fails' do
      member.with_edit_lock(by_mandataire: false) { raise ActiveRecord::Rollback }

      expect(member.reload).to be_status_completed
    end

    it 'rolls back the mandataire edit and its notification when the edit fails' do
      expect do
        member.with_edit_lock(by_mandataire: true) do
          member.note_edit(by_mandataire: true)
          raise ActiveRecord::Rollback
        end
      end.not_to have_enqueued_job(NotifyCoTraitantOfMandataireEditJob)
      expect(member.reload.mandataire_edited_at).to be_nil
    end
  end

  describe '#register_edit' do
    it 'moves the member to in_progress when they edit their own form' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      member.register_edit(by_mandataire: false)

      expect(member.reload).to be_status_in_progress
    end

    it 'keeps a pending mandataire edit when the co_traitant edits their form, so that they are still told' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed, mandataire_edited_at: 1.hour.ago)

      member.register_edit(by_mandataire: false)

      expect(member.reload.mandataire_edited_at).to be_present
    end

    it 'moves a member who never transmitted to in_progress when the mandataire edits their form' do
      member = create(:grouping_member, :co_traitant, grouping:)

      member.register_edit(by_mandataire: true)

      expect(member.reload).to be_status_in_progress
    end

    it 'keeps a transmitted member completed while the mandataire only goes through their form' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      member.register_edit(by_mandataire: true)

      expect(member.reload).to be_status_completed
    end

    it 'keeps a transmitted member to complete while the mandataire only goes through their form' do
      application = create(:market_application, :completed, public_market:, siret: '35600000000048')
      member = create(:grouping_member, :co_traitant, grouping:, siret: '35600000000048', market_application: application,
        status: :to_complete, to_complete_reason: :lot_added)

      member.register_edit(by_mandataire: true)

      expect(member.reload).to be_status_to_complete
    end

    it 'records no mandataire edit by itself, since nothing has changed yet' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      member.register_edit(by_mandataire: true)

      expect(member.reload.mandataire_edited_at).to be_nil
    end
  end

  describe '#display_name' do
    it 'shows the company name when it is known' do
      member = build(:grouping_member, :co_traitant, grouping:, company_name: 'Menuiseries de Loire SARL')

      expect(member.display_name).to eq('Menuiseries de Loire SARL')
    end

    it 'falls back on the siret while the company name is unknown' do
      member = build(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', company_name: '')

      expect(member.display_name).to eq('80245139600021')
    end
  end

  describe '#form_entry_step' do
    it 'starts with the company identification for a member who never started' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :to_prepare)

      expect(member.form_entry_step(market_with_lots: true)).to eq(:company_identification)
    end

    it 'reopens the lot selection of a started member when the market has lots' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      expect(member.form_entry_step(market_with_lots: true)).to eq(:lot_selection)
    end

    it 'reopens the first form step of a started member when the market has no lots' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :in_progress)

      expect(member.form_entry_step(market_with_lots: false)).to eq(:market_information)
    end

    it 'looks up the lots of the market by default' do
      create(:lot, public_market:)
      member = create(:grouping_member, :co_traitant, grouping:, status: :to_complete)

      expect(member.form_entry_step).to eq(:lot_selection)
    end
  end

  describe '#note_edit' do
    it 'records the mandataire edit of a completed member and sends it back in progress for the mandataire to finish' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      member.note_edit(by_mandataire: true)

      expect(member.reload).to be_status_in_progress
      expect(member.mandataire_edited_at).to be_present
    end

    it 'sends back in progress a member whose part the buyer holds since a reopening, so that the change can be submitted' do
      application = create(:market_application, :completed, public_market:, siret: '35600000000048')
      member = create(:grouping_member, :co_traitant, grouping:, siret: '35600000000048', market_application: application,
        status: :transmitted)

      member.note_edit(by_mandataire: true)

      expect(member.reload).to be_status_in_progress
      expect(member.mandataire_edited_at).to be_present
    end

    it 'schedules the notification of the co_traitant once the edit session is over' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      expect { member.note_edit(by_mandataire: true) }
        .to have_enqueued_job(NotifyCoTraitantOfMandataireEditJob).with(member.id)
        .at(a_value_within(5.seconds).of(MarketApplication::EDIT_SESSION_TIMEOUT.from_now))
    end

    it 'records nothing when the member edits their own form' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      member.note_edit(by_mandataire: false)

      expect(member.reload.mandataire_edited_at).to be_nil
    end

    it 'records nothing when the mandataire edits a form never transmitted' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :in_progress)

      member.note_edit(by_mandataire: true)

      expect(member.reload.mandataire_edited_at).to be_nil
    end
  end

  describe '#consume_mandataire_edit!' do
    let(:member) { create(:grouping_member, :co_traitant, grouping:, status: :completed) }

    it 'clears a pending mandataire edit and reports it' do
      member.update!(mandataire_edited_at: Time.current)

      expect(member.consume_mandataire_edit!).to be true
      expect(member.reload.mandataire_edited_at).to be_nil
    end

    it 'reports nothing when no mandataire edit is pending' do
      expect(member.consume_mandataire_edit!).to be false
    end
  end

  describe '#mandataire_edit_settled?' do
    let(:member) { create(:grouping_member, :co_traitant, grouping:, status: :completed) }

    it 'waits for the edit session of the mandataire to be over' do
      member.update!(mandataire_edited_at: 10.minutes.ago)

      expect(member).not_to be_mandataire_edit_settled
    end

    it 'is settled once the mandataire stopped editing for the whole session timeout' do
      member.update!(mandataire_edited_at: 31.minutes.ago)

      expect(member).to be_mandataire_edit_settled
    end

    it 'is not settled when no mandataire edit is pending' do
      expect(member).not_to be_mandataire_edit_settled
    end
  end

  describe '#with_grouping_lock' do
    let(:member) { create(:grouping_member, :co_traitant, grouping:, status: :completed) }

    it 'runs the block without changing the member status' do
      result = member.with_grouping_lock { :done }

      expect(result).to eq(:done)
      expect(member.reload).to be_status_completed
    end

    it 'refuses to run the block once the grouping has been submitted' do
      member
      grouping.update!(submitted_at: Time.current)
      ran = false

      result = member.with_grouping_lock { ran = true }

      expect(result).to be false
      expect(ran).to be false
    end
  end

  describe '#mark_completed!' do
    it 'moves any non-completed member to completed' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :in_progress)

      member.mark_completed!

      expect(member).to be_status_completed
    end
  end

  describe '.started' do
    it 'keeps the members who started their application, including those to complete' do
      started = %i[in_progress completed to_complete].map { |status| create(:grouping_member, :co_traitant, grouping:, status:) }
      create(:grouping_member, :co_traitant, grouping:, status: :to_prepare)

      expect(grouping.grouping_members.started).to match_array(started)
    end
  end

  describe '#done?' do
    it 'is true for a member who completed or transmitted its application' do
      expect(%i[completed transmitted].map { |status| build(:grouping_member, grouping:, status:).done? }).to all(be true)
      expect(build(:grouping_member, grouping:, status: :to_complete).done?).to be false
    end
  end

  describe '#mark_to_complete!' do
    it 'moves a completed member to to_complete' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      member.mark_to_complete!(reason: :lots_removed)

      expect(member.reload).to have_attributes(status: 'to_complete', to_complete_reason: 'lots_removed')
      expect(member.to_complete_at).to be_within(1.minute).of(Time.current)
    end

    it 'refuses a reason it cannot explain' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :completed)

      expect { member.mark_to_complete!(reason: :unknown) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(member.reload).to be_status_completed
    end
  end

  describe '#withdraw_lots!' do
    let(:first_lot) { create(:lot, public_market: grouping.public_market) }
    let(:second_lot) { create(:lot, public_market: grouping.public_market) }
    let(:application) do
      create(:market_application, public_market: grouping.public_market, siret: '80245139600027', application_mode: :groupement)
    end
    let(:member) do
      create(:grouping_member, :co_traitant, grouping:, market_application: application, siret: application.siret)
    end

    before { application.lots << [first_lot, second_lot] }

    it 'takes the lots out of the application and remembers them' do
      member.withdraw_lots!([first_lot.id])

      expect(application.reload.lots).to contain_exactly(second_lot)
      expect(member.reload.withdrawn_lot_ids).to eq([first_lot.id])
    end

    it 'only remembers the lots the member had' do
      other_lot = create(:lot, public_market: grouping.public_market)

      member.withdraw_lots!([first_lot.id, other_lot.id])

      expect(member.reload.withdrawn_lot_ids).to eq([first_lot.id])
    end
  end

  describe '#record_lots_change!' do
    let(:member) { create(:grouping_member, :co_traitant, grouping:, lost_type_codes: ['services']) }

    it 'dates the change and keeps the typologies lost so far' do
      member.record_lots_change!(removal: true, lost_type_codes: ['works'])

      expect(member.reload.lost_type_codes).to contain_exactly('services', 'works')
      expect(member.lots_changed_at).to eq(member.lots_removed_at)
    end

    it 'keeps the date of the last removal when the change is an addition' do
      member.update!(lots_removed_at: 2.days.ago)

      member.record_lots_change!(removal: false, lost_type_codes: [])

      expect(member.reload.lots_removed_at).to be_within(1.second).of(2.days.ago)
      expect(member.lots_changed_at).to be_within(1.minute).of(Time.current)
    end
  end

  describe 'removal of a co-traitant who already transmitted' do
    it 'is refused once a lots change moved the member to complete' do
      application = create(:market_application, :completed, public_market:, siret: '80245139601003')
      member = create(:grouping_member, :co_traitant, grouping:, market_application: application, status: :to_complete)

      expect(member.destroy).to be(false)
      expect(member.errors[:base]).to include(I18n.t('candidate.validations.grouping_member_already_completed'))
    end

    it 'is allowed for a member who never transmitted' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :in_progress)

      expect(member.destroy).to be_truthy
    end
  end

  describe '#mark_completed!' do
    it 'forgets the status it had before a lots change' do
      member = create(:grouping_member, :co_traitant, grouping:, status: :to_complete,
        status_before_to_complete: 'completed', type_codes_before_to_complete: ['works'])

      member.mark_completed!

      expect(member.reload).to have_attributes(status: 'completed', status_before_to_complete: nil, type_codes_before_to_complete: [])
    end
  end

  describe '#invitation_expired?' do
    it 'is false when the invitation is still pending and nothing has changed' do
      member = create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: Time.current)

      expect(member.invitation_expired?).to be false
    end

    it 'is false when the invitation has not been sent yet' do
      member = build(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: nil)

      expect(member.invitation_expired?).to be false
    end

    it 'is false when the co_traitant transmitted their form but the grouping is not submitted yet' do
      application = create(:market_application, :completed, public_market:, application_mode: :groupement)
      member = create(:grouping_member, :co_traitant, grouping:, market_application: application,
        invitation_token_created_at: Time.current)

      expect(member.invitation_expired?).to be false
    end

    it 'is true when the grouping has already submitted all its applications' do
      member = create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: Time.current)
      grouping.update!(submitted_at: Time.current)

      expect(member.invitation_expired?).to be true
    end

    it 'is true when the market deadline has passed' do
      expired_market = create(:public_market, :completed, editor:, deadline: 1.day.ago)
      expired_grouping = create(:grouping, public_market: expired_market)
      member = create(:grouping_member, :co_traitant, grouping: expired_grouping, invitation_token_created_at: Time.current)

      expect(member.invitation_expired?).to be true
    end
  end

  describe '#declared_lots' do
    it 'delegates to the member market_application lots' do
      lot = create(:lot, public_market:)
      application = create(:market_application, public_market:, application_mode: :groupement)
      create(:market_application_lot, market_application: application, lot:)
      member = create(:grouping_member, :co_traitant, grouping:, market_application: application)

      expect(member.declared_lots).to contain_exactly(lot)
    end

    it 'is empty when the member has no market_application yet' do
      member = create(:grouping_member, :co_traitant, grouping:, market_application: nil)

      expect(member.declared_lots).to be_empty
    end
  end

  describe 'history' do
    it 'records the creation, updates and destruction of the member' do
      member = create(:grouping_member, :co_traitant, grouping:)
      member.mark_connected!
      member.destroy!

      expect(PaperTrail::Version.where(item_type: 'GroupingMember', item_id: member.id)
        .order(:id).pluck(:event)).to eq(%w[create update destroy])
    end

    it 'never stores the invitation token, which grants access to the invitation flow' do
      member = create(:grouping_member, :co_traitant, grouping:)
      member.update!(invitation_token: 'secret-invitation-token', invitation_token_created_at: Time.current)
      member.destroy!

      versions = PaperTrail::Version.where(item_type: 'GroupingMember', item_id: member.id)
      expect(versions.pluck(:object, :object_changes).flatten.compact.join).not_to include('secret-invitation-token')
    end

    it 'keeps a digest of the invitation token on the destroy version' do
      member = create(:grouping_member, :co_traitant, grouping:)
      member.update!(invitation_token: 'secret-invitation-token', invitation_token_created_at: Time.current)
      member.destroy!

      removal = PaperTrail::Version.find_by(item_type: 'GroupingMember', item_id: member.id, event: 'destroy')
      expect(removal.invitation_token_digest)
        .to eq(GroupingMember.digest_invitation_token('secret-invitation-token'))
    end
  end

  describe '.digest_invitation_token' do
    it 'returns a SHA256 digest that differs from the token' do
      digest = described_class.digest_invitation_token('secret-invitation-token')

      expect(digest).to match(/\A\h{64}\z/)
      expect(digest).not_to include('secret-invitation-token')
    end

    it 'returns nil for a blank token' do
      expect(described_class.digest_invitation_token(nil)).to be_nil
    end
  end

  describe '.removed_with_invitation_token' do
    let!(:member) do
      create(:grouping_member, :co_traitant, grouping:, email: 'contact@menuiseries-loire.fr',
        invitation_token: 'removed_token-abc', invitation_token_created_at: Time.current)
    end

    it 'rebuilds the removed member from its history' do
      member.destroy!

      removed_member = described_class.removed_with_invitation_token('removed_token-abc')

      expect(removed_member.email).to eq('contact@menuiseries-loire.fr')
      expect(removed_member.grouping).to eq(grouping)
    end

    it 'returns nil while the member is still in the grouping' do
      expect(described_class.removed_with_invitation_token('removed_token-abc')).to be_nil
    end

    it 'returns nil for an unknown token' do
      member.destroy!

      expect(described_class.removed_with_invitation_token('unknown')).to be_nil
    end

    it 'returns nil for a blank token' do
      member.destroy!

      expect(described_class.removed_with_invitation_token('')).to be_nil
    end
  end
end
