# frozen_string_literal: true

class AddWithdrawnLotIdsToGroupingMembers < ActiveRecord::Migration[8.1]
  def change
    add_column :grouping_members, :withdrawn_lot_ids, :bigint, array: true, default: [], null: false
  end
end
