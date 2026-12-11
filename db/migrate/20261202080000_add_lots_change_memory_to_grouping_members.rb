# frozen_string_literal: true

class AddLotsChangeMemoryToGroupingMembers < ActiveRecord::Migration[8.1]
  def change
    add_column :grouping_members, :status_before_to_complete, :string
    add_column :grouping_members, :type_codes_before_to_complete, :string, array: true, default: [], null: false
  end
end
