# frozen_string_literal: true

module CoTraitantLotsChangeConcern
  DOSSIER_LOTS_ALERTS = %i[truncated new_typology].freeze

  def new_lot?(lot)
    co_traitant? && co_traitant_lots_info[:new_lot_ids].include?(lot.id)
  end

  def new_typology_lot?(lot)
    co_traitant? && co_traitant_lots_info[:new_typology_lot_ids].include?(lot.id)
  end

  def left_without_lot?
    co_traitant? && co_traitant_lots_info[:left_without_lot]
  end

  def dossier_lots_alerts
    co_traitant? ? co_traitant_lots_info[:alerts] & DOSSIER_LOTS_ALERTS : []
  end

  def truncated_typologies
    co_traitant_lots_info[:truncated_typologies]
  end

  def lots_alert_type(alert)
    Candidate::GroupingLotsNoticesPresenter.alert_type(alert)
  end

  def retransmission_pending?
    completion_requested? && @market_application.completed? && lots_saved? && mandatory_fields_complete?
  end

  def completion_requested?
    co_traitant? && @market_application.grouping_member.status_to_complete?
  end

  def mandatory_fields_complete?
    visible_market_attributes.select(&:mandatory?).all? { |attribute| response_has_data?(responses_by_attribute_id[attribute.id]) }
  end

  private

  def co_traitant_lots_info
    @co_traitant_lots_info ||= begin
      member = @market_application.grouping_member
      notices = Candidate::GroupingLotsNoticesPresenter.new(member.grouping)
      {
        new_lot_ids: notices.new_lot_ids_for(member),
        new_typology_lot_ids: notices.new_typology_lot_ids_for(member),
        left_without_lot: notices.left_without_lot?(member),
        alerts: notices.alerts_for(member),
        truncated_typologies: notices.truncated_typologies(member)
      }
    end
  end
end
