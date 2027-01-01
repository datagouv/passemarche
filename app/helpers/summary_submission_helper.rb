# frozen_string_literal: true

module SummarySubmissionHelper
  def submit_summary_button_key(market_application)
    return 'button.submit_summary_mandataire' if market_application.part_of_grouping?
    return 'button.submit_summary_solo_with_grouping' if market_application.groupement_counterpart

    'button.submit_summary'
  end
end
