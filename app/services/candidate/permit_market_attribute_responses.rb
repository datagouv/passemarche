# frozen_string_literal: true

module Candidate
  class PermitMarketAttributeResponses < ApplicationService
    def initialize(market_application:, params:)
      @market_application = market_application
      @params = params
    end

    def call
      return {} unless params.respond_to?(:each_pair)

      params.each_pair.with_object({}) do |(index, attributes), permitted|
        next unless attributes.is_a?(ActionController::Parameters)

        market_attribute = market_attributes_by_id[attributes[:market_attribute_id].to_i]
        next unless market_attribute

        permitted[index.to_s] = permit_response(market_attribute, attributes)
      end
    end

    private

    attr_reader :market_application, :params

    def permit_response(market_attribute, attributes)
      response = responses_by_attribute_id[market_attribute.id] || MarketAttributeResponse.build_for_attribute(market_attribute)

      attributes.permit(*value_field_filters(response, attributes)).to_h
        .merge(server_attributes(response, market_attribute))
    end

    def value_field_filters(response, attributes)
      attributes.keys.select { |key| response.form_field?(key) }.flat_map do |key|
        response.form_list_field?(key) ? [key, { key => [] }] : [key]
      end
    end

    def server_attributes(response, market_attribute)
      return { 'id' => response.id, 'market_attribute_id' => market_attribute.id } if response.persisted?

      { 'market_attribute_id' => market_attribute.id, 'type' => response.type }
    end

    def market_attributes_by_id
      @market_attributes_by_id ||= market_application.public_market.market_attributes.index_by(&:id)
    end

    def responses_by_attribute_id
      @responses_by_attribute_id ||= market_application.market_attribute_responses.reload.index_by(&:market_attribute_id)
    end
  end
end
