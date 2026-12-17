import { Controller } from '@hotwired/stimulus'

const RENEWAL_INTERVAL_MS = 5 * 60 * 1000
const LOCKED_STATUS = 423

export default class extends Controller {
  static values = { url: String, lockedUntil: String, refusedUrl: String }

  connect () {
    this.lastRenewalAt = 0
    this.released = false
    this.boundRenewIfDue = this.renewIfDue.bind(this)
    this.boundRelease = this.release.bind(this)
    document.addEventListener('input', this.boundRenewIfDue)
    document.addEventListener('change', this.boundRenewIfDue)
    window.addEventListener('pagehide', this.boundRelease)
  }

  disconnect () {
    document.removeEventListener('input', this.boundRenewIfDue)
    document.removeEventListener('change', this.boundRenewIfDue)
    window.removeEventListener('pagehide', this.boundRelease)
    this.release()
  }

  async renewIfDue () {
    if (Date.now() - this.lastRenewalAt < RENEWAL_INTERVAL_MS) return

    this.lastRenewalAt = Date.now()
    const response = await fetch(this.urlValue, {
      method: 'PATCH',
      credentials: 'same-origin',
      headers: { 'X-CSRF-Token': this.csrfToken(), Accept: 'application/json' }
    })
    if (response.status === LOCKED_STATUS) {
      this.released = true
      window.location.assign(this.refusedUrlValue)
      return
    }
    if (response.ok) this.lockedUntilValue = (await response.json()).locked_until
  }

  release () {
    if (this.released) return

    this.released = true
    const body = new FormData()
    body.append('_method', 'delete')
    body.append('authenticity_token', this.csrfToken())
    body.append('locked_until', this.lockedUntilValue)
    navigator.sendBeacon(this.urlValue, body)
  }

  csrfToken () {
    return document.querySelector('meta[name="csrf-token"]')?.content
  }
}
