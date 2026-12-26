import { Controller } from '@hotwired/stimulus'

const PARALLEL = 3
const ATTEMPTS = 4

// Uploads a seed packet straight to object storage in signed parts. Failed parts are retried, and choosing the same
// file after an interruption sends only what storage does not already hold.
export default class extends Controller {
  static targets = ['file', 'submit', 'progress', 'bar', 'status', 'error']
  static values = {
    startUrl: String, partUrl: String, completeUrl: String,
    uploading: String, finishing: String, failed: String
  }

  async submit (event) {
    const file = this.fileTarget.files[0]
    if (!file) return

    event.preventDefault()
    this.busy(true)
    try {
      const upload = await this.post(this.startUrlValue, { filename: file.name, byte_size: file.size })
      await this.sendParts(file, upload)
      this.statusTarget.textContent = this.finishingValue
      const done = await this.post(this.completeUrlValue, { import_id: upload.import_id })
      window.location.assign(done.location)
    } catch (error) {
      this.errorTarget.textContent = `${this.failedValue} ${error.message}`
      this.errorTarget.hidden = false
      this.busy(false)
    }
  }

  async sendParts (file, upload) {
    const stored = new Set(upload.stored)
    const waiting = []
    for (let number = 1; number <= upload.part_count; number++) {
      if (!stored.has(number)) waiting.push(number)
    }

    let done = stored.size
    this.show(done, upload.part_count)
    const worker = async () => {
      while (waiting.length) {
        const number = waiting.shift()
        const start = (number - 1) * upload.part_size
        await this.sendPart(upload, number, file.slice(start, start + upload.part_size))
        this.show(++done, upload.part_count)
      }
    }
    await Promise.all(Array.from({ length: PARALLEL }, worker))
  }

  async sendPart (upload, number, body, attempt = 1) {
    try {
      const { url } = await this.post(this.partUrlValue, { import_id: upload.import_id, part_number: number })
      const response = await fetch(url, { method: 'PUT', body })
      if (!response.ok) throw new Error(`HTTP ${response.status}`)
    } catch (error) {
      if (attempt >= ATTEMPTS) throw error

      await new Promise(resolve => setTimeout(resolve, 1000 * 2 ** attempt))
      await this.sendPart(upload, number, body, attempt + 1)
    }
  }

  async post (url, data) {
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    const response = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json', 'X-CSRF-Token': token },
      body: JSON.stringify(data)
    })
    const result = await response.json().catch(() => ({}))
    if (!response.ok) throw new Error(result.error || `HTTP ${response.status}`)

    return result
  }

  show (done, total) {
    const percent = Math.floor((done / total) * 100)
    this.barTarget.style.width = `${percent}%`
    this.progressTarget.setAttribute('aria-valuenow', percent)
    this.statusTarget.textContent = `${this.uploadingValue} ${percent}%`
  }

  busy (busy) {
    this.submitTarget.disabled = busy
    this.fileTarget.disabled = busy
    this.progressTarget.hidden = !busy
    if (busy) this.errorTarget.hidden = true
  }
}
