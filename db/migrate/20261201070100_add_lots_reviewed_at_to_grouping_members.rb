# frozen_string_literal: true

class AddLotsReviewedAtToGroupingMembers < ActiveRecord::Migration[8.1]
  def change
    add_column :grouping_members, :lots_reviewed_at, :datetime
  end
end
