# frozen_string_literal: true

class AddLastSubmittedAtToGroupings < ActiveRecord::Migration[8.1]
  def change
    add_column :groupings, :last_submitted_at, :datetime
  end
end
