import { Controller } from '@hotwired/stimulus'

// Records that a discussion was read once it is actually on screen. A page preloaded on hover never connects.
export default class extends Controller {
  static values = { url: String }

  async connect() {
    if (document.documentElement.hasAttribute('data-turbo-preview')) return

    const response = await fetch(this.urlValue, {
      method: 'POST',
      credentials: 'same-origin',
      keepalive: true,
      headers: { 'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]')?.content || '' }
    })
    if (response.ok) this.element.dataset.readMarked = 'true'
  }
}
