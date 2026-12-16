# frozen_string_literal: true

module Candidate
  class CloseEditSession < ApplicationOrganizer
    organize SettleMandataireEdit, ReleaseEditLock
  end
end
