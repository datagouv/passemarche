# frozen_string_literal: true

class AddLotsChangeNoticeToGroupingMembers < ActiveRecord::Migration[8.1]
  def change
    change_table :grouping_members, bulk: true do |t|
      t.datetime :lots_changed_at
      t.datetime :lots_removed_at
      t.string :to_complete_reason
      t.datetime :to_complete_at
      t.string :lost_type_codes, array: true, default: [], null: false
    end
  end
end
