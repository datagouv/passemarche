import { Controller } from "@hotwired/stimulus"

const STORAGE_KEY = "passemarche:snowfall-seen"
const FALL_DURATION_MS = 8000

let seenDuringThisVisit = false

export default class extends Controller {
  connect() {
    if (this.alreadySeen() || this.prefersReducedMotion()) {
      this.element.remove()
      return
    }

    if (document.visibilityState === "visible") {
      this.startFalling()
    } else {
      this.startWhenVisible = () => {
        if (document.visibilityState === "visible") this.startFalling()
      }
      document.addEventListener("visibilitychange", this.startWhenVisible)
    }
  }

  disconnect() {
    clearTimeout(this.removalTimeout)
    this.stopWaitingForVisibility()
  }

  startFalling() {
    this.stopWaitingForVisibility()
    this.markAsSeen()
    this.element.classList.add("snowfall--falling")
    this.removalTimeout = setTimeout(() => this.element.remove(), FALL_DURATION_MS)
  }

  stopWaitingForVisibility() {
    if (!this.startWhenVisible) return

    document.removeEventListener("visibilitychange", this.startWhenVisible)
    this.startWhenVisible = null
  }

  prefersReducedMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }

  alreadySeen() {
    if (seenDuringThisVisit) return true

    try {
      return sessionStorage.getItem(STORAGE_KEY) === "1"
    } catch {
      return false
    }
  }

  markAsSeen() {
    seenDuringThisVisit = true

    try {
      sessionStorage.setItem(STORAGE_KEY, "1")
    } catch {
      return
    }
  }
}
