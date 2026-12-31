class MarketAttributeResponse::FileUpload < MarketAttributeResponse
  include MarketAttributeResponse::FileAttachable
  include MarketAttributeResponse::JsonValidatable

  def self.form_field_names
    %w[files]
  end

  store_accessor :value

  def self.json_schema_properties
    ['files']
  end

  def self.json_schema_required
    []
  end

  def self.json_schema_error_field
    :documents
  end
end
