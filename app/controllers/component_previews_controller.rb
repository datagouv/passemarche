# frozen_string_literal: true

class ComponentPreviewsController < ViewComponentsController
  around_action :discard_database_writes

  private

  def discard_database_writes
    ActiveRecord::Base.transaction(requires_new: true) do
      yield
      raise ActiveRecord::Rollback
    end
  end
end
