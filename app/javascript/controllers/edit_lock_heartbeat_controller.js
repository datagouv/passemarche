import { Controller } from '@hotwired/stimulus'

const RENEWAL_INTERVAL_MS = 5 * 60 * 1000
const LOCKED_STATUS = 423
const UNAUTHORIZED_STATUS = 401

export default class extends Controller {
  static values = { url: String, refusedUrl: String }

  connect () {
    this.renewOnNextInput()
    this.boundRenewIfDue = this.renewIfDue.bind(this)
    this.boundRenewOnNextInput = this.renewOnNextInput.bind(this)
    document.addEventListener('input', this.boundRenewIfDue)
    document.addEventListener('change', this.boundRenewIfDue)
    document.addEventListener('visibilitychange', this.boundRenewOnNextInput)
    window.addEventListener('pageshow', this.boundRenewOnNextInput)
  }

  disconnect () {
    document.removeEventListener('input', this.boundRenewIfDue)
    document.removeEventListener('change', this.boundRenewIfDue)
    document.removeEventListener('visibilitychange', this.boundRenewOnNextInput)
    window.removeEventListener('pageshow', this.boundRenewOnNextInput)
  }

  renewOnNextInput () {
    this.lastRenewalAt = 0
  }

  async renewIfDue () {
    if (Date.now() - this.lastRenewalAt < RENEWAL_INTERVAL_MS) return

    this.lastRenewalAt = Date.now()
    try {
      const response = await fetch(this.urlValue, {
        method: 'PATCH',
        credentials: 'same-origin',
        redirect: 'manual',
        headers: {
          'X-CSRF-Token': this.metaContent('csrf-token'),
          'X-Edit-Lock-Token': this.metaContent('edit-lock-token'),
          Accept: 'application/json'
        }
      })
      this.handle(response)
    } catch (error) {
      this.renewOnNextInput()
    }
  }

  handle (response) {
    if (response.status === LOCKED_STATUS) return window.location.assign(this.refusedUrlValue)
    if (response.status === UNAUTHORIZED_STATUS || response.type === 'opaqueredirect') return window.location.reload()
    if (!response.ok) this.renewOnNextInput()
  }

  metaContent (name) {
    return document.querySelector(`meta[name="${name}"]`)?.content || ''
  }
}
