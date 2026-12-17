import { Controller } from '@hotwired/stimulus'

const RENEWAL_INTERVAL_MS = 5 * 60 * 1000

export default class extends Controller {
  static values = { url: String }

  connect () {
    this.lastRenewalAt = Date.now()
    this.boundRenewIfDue = this.renewIfDue.bind(this)
    document.addEventListener('input', this.boundRenewIfDue)
    document.addEventListener('change', this.boundRenewIfDue)
  }

  disconnect () {
    document.removeEventListener('input', this.boundRenewIfDue)
    document.removeEventListener('change', this.boundRenewIfDue)
  }

  renewIfDue () {
    if (Date.now() - this.lastRenewalAt < RENEWAL_INTERVAL_MS) return

    this.lastRenewalAt = Date.now()
    const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content
    fetch(this.urlValue, {
      method: 'PATCH',
      credentials: 'same-origin',
      headers: { 'X-CSRF-Token': csrfToken, Accept: 'application/json' }
    })
  }
}
