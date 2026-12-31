# frozen_string_literal: true

class BackfillSolidaireCoTraitantLots < ActiveRecord::Migration[8.1]
  def up
    result = AssignGroupingLotsToSolidaireCoTraitants.call(created_before: Time.current)
    raise ActiveRecord::MigrationError, result.message if result.failure?

    say "#{result.assigned_count} co-traitant application(s) received the lots of their solidaire grouping"
  end

  def down; end
end
