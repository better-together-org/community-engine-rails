import { Controller } from '@hotwired/stimulus'

const PARALLEL = 3
const ATTEMPTS = 4

// Uploads a seed packet straight to object storage in signed parts. Failed parts are retried, and choosing the same
// file after an interruption sends only what storage does not already hold.
export default class extends Controller {
  static targets = ['file', 'submit', 'progress', 'bar', 'status', 'error', 'fallback']
  static values = {
    startUrl: String, partUrl: String, completeUrl: String,
    uploading: String, finishing: String, failed: String
  }

  disconnect () {
    this.abort?.abort()
  }

  // The plain form post, for when this browser cannot reach the storage.
  throughServer () {
    this.element.submit()
  }

  async submit (event) {
    const file = this.fileTarget.files[0]
    if (!file) return

    event.preventDefault()
    this.busy(true)
    // Each run has its own signal, so a worker left over from an earlier try can never join a later one.
    this.abort = new AbortController()
    const run = this.abort
    try {
      const upload = await this.post(this.startUrlValue,
        { filename: file.name, byte_size: file.size, modified: file.lastModified }, run.signal)
      await this.sendParts(file, upload, run.signal)
      this.statusTarget.textContent = this.finishingValue
      const done = await this.post(this.completeUrlValue, { import_id: upload.import_id }, run.signal)
      if (!done.location) throw new Error('')

      window.location.assign(done.location)
    } catch (error) {
      if (!this.element.isConnected) return

      run.abort() // stops the parts still being sent
      this.fallbackTarget.hidden = false
      // Only the server's own message is translated; browser and HTTP errors are not shown.
      this.errorTarget.textContent = [this.failedValue, error.reason].filter(Boolean).join(' ')
      this.errorTarget.hidden = false
      this.busy(false)
    }
  }

  async sendParts (file, upload, signal) {
    const stored = new Set(upload.stored)
    const waiting = []
    for (let number = 1; number <= upload.part_count; number++) {
      if (!stored.has(number)) waiting.push(number)
    }

    let done = stored.size
    this.statusTarget.textContent = this.uploadingValue // announced once; the progress bar carries the percent
    this.show(done, upload.part_count)
    const worker = async () => {
      while (waiting.length && !signal.aborted) {
        const number = waiting.shift()
        const start = (number - 1) * upload.part_size
        await this.sendPart(upload, number, file.slice(start, start + upload.part_size), signal)
        if (signal.aborted) return
        this.show(++done, upload.part_count)
      }
    }
    await Promise.all(Array.from({ length: PARALLEL }, worker))
  }

  async sendPart (upload, number, body, signal, attempt = 1) {
    try {
      const { url } = await this.post(this.partUrlValue, { import_id: upload.import_id, part_number: number }, signal)
      const response = await fetch(url, { method: 'PUT', body, signal })
      // Every storage error is retried: a slow part is reported as a 400.
      if (!response.ok) throw new Error(`HTTP ${response.status}`)
    } catch (error) {
      // A refusal will not change on another try.
      if (attempt >= ATTEMPTS || error.refused || signal.aborted) throw error

      await new Promise(resolve => setTimeout(resolve, 1000 * 2 ** attempt))
      signal.throwIfAborted()
      await this.sendPart(upload, number, body, signal, attempt + 1)
    }
  }

  async post (url, data, signal) {
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    const response = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Accept: 'application/json', 'X-CSRF-Token': token },
      body: JSON.stringify(data),
      signal
    })
    const result = await response.json().catch(() => ({}))
    if (!response.ok) throw this.failure(result.error, response.status)

    return result
  }

  failure (reason, status) {
    const error = new Error(reason || `HTTP ${status}`)
    error.reason = reason
    error.refused = status >= 400 && status < 500 && status !== 408 && status !== 429
    return error
  }

  show (done, total) {
    const percent = Math.floor((done / total) * 100)
    this.barTarget.style.width = `${percent}%`
    this.barTarget.textContent = `${percent}%`
    this.progressTarget.setAttribute('aria-valuenow', percent)
  }

  busy (busy) {
    this.submitTarget.disabled = busy
    this.fileTarget.disabled = busy
    this.progressTarget.hidden = !busy
    if (busy) {
      this.errorTarget.hidden = true
      this.fallbackTarget.hidden = true
    }
  }
}
