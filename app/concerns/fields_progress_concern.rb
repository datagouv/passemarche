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

  def fields_to_complete?
    visible_market_attributes.any? do |attr|
      response = responses_by_attribute_id[attr.id]
      response_to_complete?(response)
    end
  end

  private

  def response_has_data?(response)
    return false if response.nil? || response.new_record?

    has_documents = response.respond_to?(:documents) && response.documents.attached?
    has_value = response.value.any? { |_, v| v.present? }

    has_documents || has_value
  end

  def response_to_complete?(response)
    return true if response.nil?
    return true if response.partially_filled?
    return false if response.auto? && !response.candidate_completes_api_gaps?
    return true if response.new_record?

    !(attached_documents?(response) || filled_value?(response.value))
  end

  def attached_documents?(response)
    response.respond_to?(:documents) && response.documents.attached?
  end

  def filled_value?(data)
    case data
    when Hash then data.except('_api_fields').values.any? { |nested| filled_value?(nested) }
    when Array then data.any? { |nested| filled_value?(nested) }
    else data.present?
    end
  end
end
