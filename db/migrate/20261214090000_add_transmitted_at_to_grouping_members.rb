# frozen_string_literal: true

class AddTransmittedAtToGroupingMembers < ActiveRecord::Migration[8.1]
  def change
    add_column :grouping_members, :transmitted_at, :datetime
  end
end
