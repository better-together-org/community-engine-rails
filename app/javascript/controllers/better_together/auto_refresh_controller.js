import { Controller } from '@hotwired/stimulus'

// Fallback for a live page whose socket is down: revisits the current page on a slow timer while connected.
export default class extends Controller {
  static values = { interval: { type: Number, default: 30000 } }

  connect () {
    this.timer = setTimeout(() => window.Turbo.visit(window.location.href, { action: 'replace' }), this.intervalValue)
  }

  disconnect () {
    clearTimeout(this.timer)
  }
}
