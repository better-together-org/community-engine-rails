import { Controller } from '@hotwired/stimulus'

// Fallback for a live page that misses a cable signal. Asks for the current page on a slow timer and reloads only
// when the state it shows has changed, so a healthy page keeps its scroll position and focus. A failed request is
// tried again on the next tick.
export default class extends Controller {
  static targets = ['count']
  static values = { interval: { type: Number, default: 30000 }, state: String }

  connect () {
    // A signal sent before the subscription was up is lost, so look once soon after loading as well.
    this.first = setTimeout(() => this.check(), Math.min(3000, this.intervalValue))
    this.timer = setInterval(() => this.check(), this.intervalValue)
  }

  disconnect () {
    clearTimeout(this.first)
    clearInterval(this.timer)
  }

  async check () {
    const response = await fetch(window.location.href, { headers: { Accept: 'text/html' } }).catch(() => null)
    if (!response?.ok || !this.element.isConnected) return

    const page = new DOMParser().parseFromString(await response.text(), 'text/html')
    const fresh = page.getElementById(this.element.id)
    if (fresh?.getAttribute(`data-${this.identifier}-state-value`) !== this.stateValue) {
      window.Turbo.visit(window.location.href, { action: 'replace' })
      return
    }

    const count = fresh.querySelector(`#${this.countTarget.id}`)?.textContent.trim()
    if (count) this.countTarget.textContent = count
  }
}
