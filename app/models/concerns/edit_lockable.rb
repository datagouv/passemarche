# frozen_string_literal: true

module EditLockable
  extend ActiveSupport::Concern

  EDIT_SESSION_TIMEOUT = 30.minutes
  EDIT_LOCK_ATTRIBUTES = %i[edit_locked_by_user_id edit_locked_until edit_lock_token].freeze

  included do
    belongs_to :edit_locked_by_user, class_name: 'User', optional: true
  end

  def lock_edit!(user)
    locked_until = EDIT_SESSION_TIMEOUT.from_now
    return true if keep_own_edit_lock(user, locked_until)

    token = SecureRandom.urlsafe_base64(24)
    taken = self.class.where(id:).and(free_edit_lock)
      .update_all(edit_locked_by_user_id: user.id, edit_locked_until: locked_until, edit_lock_token: token)
    return false if taken.zero?

    write_edit_lock(user.id, locked_until, token)
    true
  end

  def unlock_edit!(user, locked_until: nil)
    scope = self.class.where(id:, edit_locked_by_user_id: user.id)
    scope = scope.where(edit_locked_until: locked_until) if locked_until
    return if scope.update_all(edit_locked_until: nil).zero?

    write_edit_lock(user.id, nil, edit_lock_token)
  end

  def edit_locked?
    edit_locked_until.present? && edit_locked_until.future?
  end

  def edit_lock_holder
    edit_locked_by_user if edit_locked?
  end

  def edit_locked_by_someone_else?(user)
    edit_locked? && edit_locked_by_user_id != user.id
  end

  def stale_edit_lock_token?(token)
    token.present? && token != edit_lock_token
  end

  private

  def keep_own_edit_lock(user, locked_until)
    kept = self.class.where(id:, edit_locked_by_user_id: user.id).update_all(edit_locked_until: locked_until)
    return false if kept.zero?

    write_edit_lock(user.id, locked_until, self.class.where(id:).pick(:edit_lock_token))
    true
  end

  def free_edit_lock
    self.class.where(edit_locked_until: nil).or(self.class.where(edit_locked_until: ..Time.current))
  end

  def write_edit_lock(user_id, locked_until, token)
    self.edit_locked_by_user_id = user_id
    self.edit_locked_until = locked_until
    self.edit_lock_token = token
    clear_attribute_changes(EDIT_LOCK_ATTRIBUTES)
  end
end
