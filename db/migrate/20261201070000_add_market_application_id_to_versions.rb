# frozen_string_literal: true

class AddMarketApplicationIdToVersions < ActiveRecord::Migration[8.1]
  def change
    add_column :versions, :market_application_id, :bigint
    add_index :versions, :market_application_id
  end
end
