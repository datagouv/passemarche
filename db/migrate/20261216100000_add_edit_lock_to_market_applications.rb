# frozen_string_literal: true

class AddEditLockToMarketApplications < ActiveRecord::Migration[8.1]
  def change
    add_reference :market_applications, :edit_locked_by_user, foreign_key: { to_table: :users }
    add_column :market_applications, :edit_locked_until, :datetime
  end
end
