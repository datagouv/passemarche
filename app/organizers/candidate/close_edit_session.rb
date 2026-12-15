# frozen_string_literal: true

module Candidate
  class CloseEditSession < ApplicationOrganizer
    organize NotifyCoTraitantOfMandataireEdit
  end
end
