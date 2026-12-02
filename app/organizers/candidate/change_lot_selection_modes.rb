# frozen_string_literal: true

module Candidate
  class ChangeLotSelectionModes < ApplicationOrganizer
    organize SetLotSelectionModes,
      NotifyCoTraitantsOfLotsChange
  end
end
