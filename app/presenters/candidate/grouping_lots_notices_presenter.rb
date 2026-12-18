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

    def changed_at_for(member)
      member.lots_changed_at if since_last_submission?(member.lots_changed_at)
    end

    def status_reason(member)
      return unless member.status_to_complete? && member.to_complete_reason.present? && member.to_complete_at

      I18n.t("candidate.grouping_dashboard.status_reason.#{member.to_complete_reason}",
        date: I18n.l(member.to_complete_at.to_date, format: :day_month))
    end

    def left_without_lot?(member)
      member.lots_removed_at.present? && member.market_application&.grouping_lots_missing?
    end

    def lots_modified?(member)
      return false if member.mandataire? || member.declared_lots.empty?

      since_last_submission?(member.lots_removed_at)
    end

    def removed_lots_for(member)
      groupement_lots_changed_for?(member) ? lots_with_ids(history_for(member).removed_lot_ids) : []
    end

    def lot_tag_for(member, lot)
      return unless groupement_lots_changed_for?(member)
      return :removed if history_for(member).removed_lot_ids.include?(lot.id)

      :added if history_for(member).added_lot_ids.include?(lot.id)
    end

    def new_lot_ids_for(member)
      return [] if @grouping.legal_type_solidaire?

      added_lot_ids = @grouping.lots_history(since: member.lots_reviewed_at || member.invitation_token_created_at).present_added_lot_ids
      added_lot_ids - (member.market_application&.lot_ids || [])
    end

    def new_typology_lot_ids_for(member)
      return [] unless member.done? || member.holding_for_new_typology?

      application = member.market_application
      known_codes = member.type_codes_before_to_complete.presence || application.applicable_market_type_codes
      application.groupement_scope_lots.includes(:market_type, :platform_market_type)
        .select { |lot| (type_codes_of(lot) - known_codes).any? }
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
      kept_codes & member.lost_type_codes
    end

    def truncated_typologies(member)
      truncated_type_codes(member).map { |code| I18n.t("market_types.#{code}", default: code.humanize).downcase }.to_sentence
    end

    private

    def type_codes_of(lot)
      @grouping.public_market.applicable_market_type_codes_for([lot.effective_market_type])
    end

    def since_last_submission?(time)
      since = @grouping.lots_changes_since
      time.present? && since.present? && !@grouping.submitted? && time >= since
    end

    def groupement_lots_changed_for?(member)
      history = history_for(member)
      !@grouping.submitted? && (history.added_lot_ids.any? || history.removed_lot_ids.any?)
    end

    def history_for(member)
      @histories ||= {}
      @histories[member.id] ||= @grouping.lots_history(since: @grouping.lots_changes_since(invited_at: member.invitation_token_created_at))
    end

    def lots_with_ids(lot_ids)
      @grouping.public_market.lots.where(id: lot_ids).ordered.includes(:market_type, :platform_market_type).to_a
    end
  end
end
