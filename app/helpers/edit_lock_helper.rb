# frozen_string_literal: true

module EditLockHelper
  def edit_lock_token_field
    return if held_edit_lock_application.nil?

    hidden_field_tag :edit_lock_token, held_edit_lock_application.edit_lock_token, id: nil
  end
end
