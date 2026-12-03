# frozen_string_literal: true

module Candidate
  class GroupingLotsNoticesPresenter
    ALERT_TYPES = { no_lot_left: :warning, new_typology: :warning, truncated: :info, lot_added: :info }.freeze

    def self.alert_type(alert)
      ALERT_TYPES.fetch(alert)
    end

    def initialize(grouping)
      @grouping = grouping
    end

    def changed_at
      return if @grouping.submitted? || (history.added_lot_ids.empty? && history.removed_lot_ids.empty?)

      history.changed_at
    end

    def status_reason(member)
      return unless member.status_to_complete? && changed_at

      reason = @grouping.legal_type_solidaire? || member.status_before_to_complete.present? ? :lot_added : :lots_removed
      I18n.t("candidate.grouping_dashboard.status_reason.#{reason}", date: I18n.l(changed_at.to_date, format: :day_month))
    end

    def left_without_lot?(member)
      member.co_traitant? && !@grouping.legal_type_solidaire? && member.status_to_complete? && member.declared_lots.empty?
    end

    def lots_modified?(member)
      return false if member.mandataire? || member.declared_lots.empty? || member.market_application.nil?

      member_history(member).dropped_lot_ids.intersect?(history.removed_lot_ids)
    end

    def removed_lots
      @removed_lots ||= changed_at ? lots_with_ids(history.removed_lot_ids) : []
    end

    def lot_tag(lot)
      return unless changed_at
      return :removed if history.removed_lot_ids.include?(lot.id)

      :added if history.added_lot_ids.include?(lot.id)
    end

    def new_lot_ids_for(member)
      return [] if @grouping.legal_type_solidaire?

      @grouping.lots_history(since: member.lots_reviewed_at || member.invitation_token_created_at).added_lot_ids
    end

    def new_typology_lot_ids_for(member)
      return [] unless member.status_completed? || member.status_before_to_complete.present?

      application = member.market_application
      known_codes = member.type_codes_before_to_complete.presence || application.applicable_market_type_codes
      application.groupement_scope_lots.includes(:market_type, :platform_market_type)
        .select { |lot| lot.effective_market_type && known_codes.exclude?(lot.effective_market_type.code) }
        .map(&:id)
    end

    def alerts_for(member)
      return [] if @grouping.locked?

      [
        (:no_lot_left if left_without_lot?(member)),
        (:new_typology if @grouping.legal_type_solidaire? && member.status_to_complete?),
        (:truncated if truncated_type_codes(member).any? && !left_without_lot?(member)),
        (:lot_added if new_lot_ids_for(member).any? && !left_without_lot?(member))
      ].compact
    end

    def truncated_type_codes(member)
      kept_codes = member.market_application&.kept_inapplicable_market_type_codes || []
      kept_codes & removed_type_codes
    end

    def truncated_typologies(member)
      truncated_type_codes(member).map { |code| I18n.t("market_types.#{code}", default: code.humanize).downcase }.to_sentence
    end

    private

    def removed_type_codes
      @removed_type_codes ||= lots_with_ids(history.removed_lot_ids).filter_map { |lot| lot.effective_market_type&.code }.uniq
    end

    def history
      @history ||= @grouping.lots_history
    end

    def member_history(member)
      MarketApplicationLotsHistory.new(member.market_application, since: @grouping.invitations_sent_at)
    end

    def lots_with_ids(lot_ids)
      @grouping.public_market.lots.where(id: lot_ids).ordered.includes(:market_type, :platform_market_type).to_a
    end
  end
end
