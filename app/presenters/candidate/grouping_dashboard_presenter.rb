# frozen_string_literal: true

module Candidate
  class GroupingDashboardPresenter
    OWN_ACTIONS = {
      invited: [:prepare], to_prepare: [:prepare], in_progress: [:edit], completed: [:edit], to_complete: [:complete],
      transmitted: [:edit]
    }.freeze
    OTHER_MEMBER_ACTIONS_BY_VIEWER = {
      mandataire: %i[edit_co_traitant copy_link],
      co_traitant: []
    }.freeze
    CO_TRAITANT_LOCK_NOTICES = {
      submitted: { key: 'co_traitant_submission_done', color: :success },
      deadline_passed: { key: 'co_traitant_deadline_passed', color: :warning }
    }.freeze
    SUBMISSION_NOTICES = {
      ready: { title: 'candidate.grouping_dashboard.submission_ready_title',
               body: 'candidate.grouping_dashboard.submission_ready_body', color: :success },
      pending: { title: 'candidate.grouping_dashboard.submission_pending_title',
                 body: 'candidate.grouping_dashboard.submission_pending_body', color: :warning },
      reopened_pending: { title: 'candidate.grouping_dashboard.reopened_pending_title',
                          body: 'candidate.grouping_dashboard.reopened_pending_body', color: :warning },
      reopened_ready: { title: 'candidate.grouping_dashboard.reopened_ready_title',
                        body: 'candidate.grouping_dashboard.reopened_ready_body', color: :warning },
      reopened_unchanged: { title: 'candidate.grouping_dashboard.reopened_unchanged_title',
                            body: 'candidate.grouping_dashboard.reopened_unchanged_body', color: :success }
    }.freeze
    LOT_TAG_BADGE_CLASSES = { removed: 'fr-badge--warning', added: 'fr-badge--info' }.freeze
    STATUS_BADGE_CLASSES = {
      in_progress: 'fr-badge--info fr-badge--no-icon',
      completed: 'fr-badge--success fr-badge--no-icon',
      to_complete: 'fr-badge--warning',
      transmitted: 'fr-badge--success fr-badge--no-icon'
    }.freeze

    def initialize(market_application, grouping: nil, current_member: nil)
      @market_application = market_application
      @grouping = grouping
      @current_member = current_member
    end

    def grouping
      @grouping ||= market_application.mandataire_grouping
    end

    def current_member
      @current_member ||= grouping.mandataire_grouping_member
    end

    def members
      grouping.grouping_members.includes(market_application: %i[lots public_market]).order(:role).sort_by { |member| member == current_member ? 0 : 1 }
    end

    def member_actions(member)
      return own_actions if member == current_member
      return [] if grouping.locked?

      OTHER_MEMBER_ACTIONS_BY_VIEWER.fetch(current_member.role.to_sym)
    end

    def viewing_as_co_traitant?
      current_member.co_traitant?
    end

    delegate :submitted?, :submittable?, :partially_submittable?, :reopenable?, :reopened?, to: :grouping

    def submission_notice
      notice = SUBMISSION_NOTICES.fetch(submission_state)
      date = I18n.l(grouping.last_submitted_at.to_date, format: :day_month) if reopened?

      { title: I18n.t(notice[:title]), body: I18n.t(notice[:body], date:), color: notice[:color] }
    end

    def reopening_subtitle
      held_at = grouping.buyer_submission_at
      return I18n.t('candidate.grouping_reopening.subtitle_failed_delivery') unless held_at

      key = grouping.sync_failed? ? 'subtitle_failed_delivery_previous_valid' : 'subtitle'
      I18n.t("candidate.grouping_reopening.#{key}", date: I18n.l(held_at.to_date))
    end

    def co_traitant_reopened_notice?
      viewing_as_co_traitant? && reopened? && !grouping.locked?
    end

    def co_traitant_lock_notice
      return CO_TRAITANT_LOCK_NOTICES[:submitted] if grouping.submitted?

      CO_TRAITANT_LOCK_NOTICES[:deadline_passed] if grouping.locked?
    end

    def mixed_scope?
      solo_counterpart.present?
    end

    delegate :solo_counterpart, to: :market_application
    delegate :public_market, :identifier, to: :market_application

    def solo_status_label(solo_application)
      I18n.t("candidate.grouping_dashboard.status_#{solo_status(solo_application)}")
    end

    def solo_application_completed?(solo_application)
      solo_status(solo_application) == :completed
    end

    def solo_status_badge_class(solo_application)
      STATUS_BADGE_CLASSES[solo_status(solo_application)]
    end

    def market_with_lots?
      return @market_with_lots if defined?(@market_with_lots)

      @market_with_lots = public_market.lots.exists?
    end

    def lots
      grouping.mandataire_market_application.lots.ordered.includes(:market_type, :platform_market_type)
    end

    def lots_rows
      return lots.map { |lot| [lot, nil] } unless viewing_as_co_traitant?

      (lots.to_a + lots_notices.removed_lots_for(current_member)).sort_by(&:position)
        .map { |lot| [lot, lots_notices.lot_tag_for(current_member, lot)] }
    end

    def lot_tag_badge_class(tag)
      LOT_TAG_BADGE_CLASSES.fetch(tag)
    end

    def lots_changed_on
      return unless viewing_as_co_traitant?

      changed_at = lots_notices.changed_at_for(current_member)
      I18n.l(changed_at.to_date) if changed_at
    end

    def own_lots_alerts
      viewing_as_co_traitant? ? lots_notices.alerts_for(current_member) : []
    end

    def lots_alert_type(alert)
      Candidate::GroupingLotsNoticesPresenter.alert_type(alert)
    end

    def truncated_typologies
      lots_notices.truncated_typologies(current_member)
    end

    def member_status_reason(member)
      lots_notices.status_reason(member)
    end

    def member_fields_progress?(member)
      return false if member.status_invited? || member.market_application.nil?
      return false if viewing_as_co_traitant? && member != current_member

      !left_without_lot?(member)
    end

    def declared_lots_badge(member)
      return I18n.t('candidate.grouping_dashboard.declared_lots_none') if left_without_lot?(member)

      I18n.t('candidate.grouping_dashboard.declared_lots_modified') if member_lots_modified?(member)
    end

    def member_lots_modified?(member)
      viewing_as_co_traitant? && member == current_member && lots_notices.lots_modified?(member)
    end

    def declared_lots_label(member)
      return I18n.t('candidate.grouping_dashboard.declared_lots_all') if grouping.legal_type_solidaire?

      count = member.declared_lots.size
      return I18n.t('candidate.grouping_dashboard.declared_lots_not_provided') if count.zero?

      I18n.t('candidate.grouping_dashboard.lots_count', count:)
    end

    def member_display_name(member)
      member.display_name
    end

    def member_role_label(member)
      return I18n.t("candidate.grouping_dashboard.role_self_#{member.role}") if member == current_member

      I18n.t("candidate.grouping_dashboard.role_#{member.role}")
    end

    def member_role_badge_class(member)
      return 'fr-badge--new fr-badge--no-icon' if member == current_member

      'fr-badge--info fr-badge--no-icon' if member.mandataire?
    end

    def member_status_label(member)
      status = displayed_status(member)
      return I18n.t('candidate.grouping_dashboard.status_transmitted_to_mandataire') if status == :completed && member.co_traitant?

      I18n.t("candidate.grouping_dashboard.status_#{status}")
    end

    def member_status_badge_class(member)
      STATUS_BADGE_CLASSES[displayed_status(member)]
    end

    def member_application_identifier(member)
      member.market_application.identifier
    end

    def member_invitation_sent?(member)
      member.invitation_sent?
    end

    def member_invitation_token(member)
      member.invitation_token
    end

    private

    attr_reader :market_application

    def submission_state
      return submittable? ? :ready : :pending unless reopened?
      return :reopened_pending if grouping.any_member_editing?
      return :reopened_ready if grouping.any_member_completed?

      :reopened_unchanged
    end

    def lots_notices
      @lots_notices ||= Candidate::GroupingLotsNoticesPresenter.new(grouping)
    end

    def own_actions
      status = current_member.status.to_sym
      return transmitted_once? ? [:consult] : [] if grouping.locked?
      return [:choose_lots] if left_without_lot?(current_member)

      OWN_ACTIONS.fetch(status)
    end

    def left_without_lot?(member)
      lots_notices.left_without_lot?(member)
    end

    def transmitted_once?
      current_member.done? || current_member.market_application&.completed?
    end

    def solo_status(solo_application)
      @solo_statuses ||= {}
      @solo_statuses[solo_application.id] ||= compute_solo_status(solo_application)
    end

    def compute_solo_status(solo_application)
      return :completed if solo_application.completed?

      MarketApplicationPresenter.new(solo_application).filled_fields_count.positive? ? :in_progress : :to_prepare
    end

    def displayed_status(member)
      grouping.submitted? ? :transmitted : member.status.to_sym
    end
  end
end
