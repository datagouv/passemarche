# frozen_string_literal: true

class AddEditLockTokenToMarketApplications < ActiveRecord::Migration[8.1]
  def change
    add_column :market_applications, :edit_lock_token, :string
  end
end
