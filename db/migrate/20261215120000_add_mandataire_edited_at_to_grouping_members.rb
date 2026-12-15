# frozen_string_literal: true

class AddMandataireEditedAtToGroupingMembers < ActiveRecord::Migration[8.1]
  def change
    add_column :grouping_members, :mandataire_edited_at, :datetime
  end
end
