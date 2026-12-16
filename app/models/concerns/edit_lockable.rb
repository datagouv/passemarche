# frozen_string_literal: true

module EditLockable
  extend ActiveSupport::Concern

  EDIT_SESSION_TIMEOUT = 30.minutes
  EDIT_LOCK_ATTRIBUTES = %i[edit_locked_by_user_id edit_locked_until].freeze

  included do
    belongs_to :edit_locked_by_user, class_name: 'User', optional: true
  end

  class_methods do
    def unlock_edits_by!(user)
      where(edit_locked_by_user_id: user.id).update_all(edit_locked_by_user_id: nil, edit_locked_until: nil)
    end
  end

  def lock_edit!(user)
    locked_until = EDIT_SESSION_TIMEOUT.from_now
    locked = self.class.where(id:).and(lockable_by(user))
      .update_all(edit_locked_by_user_id: user.id, edit_locked_until: locked_until)
    return false if locked.zero?

    write_edit_lock(user.id, locked_until)
    true
  end

  def unlock_edit!(user)
    self.class.where(id:).unlock_edits_by!(user)
    write_edit_lock(nil, nil) if edit_locked_by_user_id == user.id
  end

  def edit_locked_by_someone_else?(user)
    edit_locked_until.present? && edit_locked_until.future? && edit_locked_by_user_id != user.id
  end

  private

  def lockable_by(user)
    self.class.where(edit_locked_until: nil)
      .or(self.class.where(edit_locked_until: ..Time.current))
      .or(self.class.where(edit_locked_by_user_id: user.id))
  end

  def write_edit_lock(user_id, locked_until)
    self.edit_locked_by_user_id = user_id
    self.edit_locked_until = locked_until
    clear_attribute_changes(EDIT_LOCK_ATTRIBUTES)
  end
end
