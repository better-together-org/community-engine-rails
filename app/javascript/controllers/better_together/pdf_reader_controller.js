import { Controller } from "@hotwired/stimulus"

// Opens the PDF viewer under its button. On narrow screens, and without JavaScript, the link is followed
// instead, so the reader gets the whole window. A "#page-7" address opens the reader at that page.
export default class extends Controller {
  static targets = ["open", "frame", "fullscreen"]
  static values = { title: String, closeLabel: String }

  connect() {
    this.openLabel = this.openTarget.textContent
    this.element.dataset.ready = "true"
    this.followPageLink = (event) => this.openFromLink(event)
    document.addEventListener("click", this.followPageLink)
    const wanted = /^#page-(\d+)$/.exec(window.location.hash)
    if (!wanted) return

    this.openTarget.href = `${this.openTarget.href.split("#")[0]}#page=${wanted[1]}`
    if (!this.narrow) this.show()
  }

  disconnect() {
    document.removeEventListener("click", this.followPageLink)
  }

  // A link naming this reader opens it at that page. On narrow screens the link is followed instead.
  openFromLink(event) {
    const link = event.target.closest(`a[data-pdf-reader="${this.frameTarget.id}"]`)
    if (!link || event.ctrlKey || event.metaKey || event.shiftKey || this.narrow) return

    event.preventDefault()
    this.openTarget.href = link.href
    this.viewer = null
    this.show()
    this.element.scrollIntoView({ block: "start" })
  }

  toggle(event) {
    if (event.ctrlKey || event.metaKey || event.shiftKey || this.narrow) return

    event.preventDefault()
    if (this.frameTarget.hidden) this.show()
    else this.hide()
  }

  show() {
    if (!this.viewer) this.load()
    this.frameTarget.hidden = false
    this.fullscreenTarget.hidden = !document.fullscreenEnabled
    this.openTarget.textContent = this.closeLabelValue
    this.openTarget.setAttribute("aria-expanded", "true")
    this.dispatch("open", { detail: { src: this.viewer.src }, prefix: "better_together:pdf_reader" })
  }

  hide() {
    this.frameTarget.hidden = true
    this.fullscreenTarget.hidden = true
    this.openTarget.textContent = this.openLabel
    this.openTarget.setAttribute("aria-expanded", "false")
  }

  fullscreen() {
    this.viewer?.requestFullscreen()
  }

  load() {
    this.viewer = document.createElement("iframe")
    this.viewer.title = this.titleValue
    this.viewer.allow = "fullscreen"
    this.viewer.className = "w-100 border rounded"
    this.viewer.style.height = "85vh"
    this.viewer.src = this.openTarget.href
    this.frameTarget.replaceChildren(this.viewer)
  }

  get narrow() {
    return window.matchMedia("(max-width: 700px)").matches
  }
}
