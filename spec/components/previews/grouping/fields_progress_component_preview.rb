# frozen_string_literal: true

# @label Fields Progress Component
# @logical_path grouping
class Grouping::FieldsProgressComponentPreview < Lookbook::Preview
  # @label Default
  def default
    render(Grouping::FieldsProgressComponent.new(market_application: Grouping::PreviewData.mandataire_market_application))
  end
end
