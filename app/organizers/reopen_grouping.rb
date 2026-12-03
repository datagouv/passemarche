# frozen_string_literal: true

class ReopenGrouping < ApplicationOrganizer
  organize MarkGroupingAsReopened,
    NotifyCoTraitantsOfGroupingReopening
end
