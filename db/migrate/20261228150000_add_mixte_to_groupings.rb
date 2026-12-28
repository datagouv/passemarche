# frozen_string_literal: true

class AddMixteToGroupings < ActiveRecord::Migration[8.1]
  def change
    add_column :groupings, :mixte, :boolean, default: false, null: false
  end
end
