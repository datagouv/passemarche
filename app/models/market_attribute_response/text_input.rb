class MarketAttributeResponse::TextInput < MarketAttributeResponse
  include MarketAttributeResponse::TextValidatable

  def self.form_field_names
    %w[text]
  end
end
