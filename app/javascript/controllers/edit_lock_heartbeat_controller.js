import { Controller } from '@hotwired/stimulus'

const RENEWAL_INTERVAL_MS = 5 * 60 * 1000
const LOCKED_STATUS = 423

export default class extends Controller {
  static values = { url: String, refusedUrl: String }

  connect () {
    this.lastRenewalAt = 0
    this.boundRenewIfDue = this.renewIfDue.bind(this)
    document.addEventListener('input', this.boundRenewIfDue)
    document.addEventListener('change', this.boundRenewIfDue)
  }

  disconnect () {
    document.removeEventListener('input', this.boundRenewIfDue)
    document.removeEventListener('change', this.boundRenewIfDue)
  }

  async renewIfDue () {
    if (Date.now() - this.lastRenewalAt < RENEWAL_INTERVAL_MS) return

    this.lastRenewalAt = Date.now()
    const response = await fetch(this.urlValue, {
      method: 'PATCH',
      credentials: 'same-origin',
      headers: { 'X-CSRF-Token': this.csrfToken(), Accept: 'application/json' }
    })
    if (response.status === LOCKED_STATUS) window.location.assign(this.refusedUrlValue)
  }

  csrfToken () {
    return document.querySelector('meta[name="csrf-token"]')?.content
  }
}
