# frozen_string_literal: true

module FieldsProgressConcern
  def total_fields_count
    visible_market_attributes.size
  end

  def filled_fields_count
    visible_market_attributes.count do |attr|
      response = responses_by_attribute_id[attr.id]
      response_has_data?(response)
    end
  end

  def fields_complete?
    total_fields_count.positive? && filled_fields_count == total_fields_count
  end

  private

  def response_has_data?(response)
    return false if response.nil? || response.new_record?

    has_documents = response.respond_to?(:documents) && response.documents.attached?
    has_value = response.value.any? { |_, v| v.present? }

    has_documents || has_value
  end
end
