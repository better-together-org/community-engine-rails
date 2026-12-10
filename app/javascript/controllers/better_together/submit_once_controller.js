import { Controller } from "@hotwired/stimulus"

// Stops a form being submitted twice: the submit button is disabled the moment the form is sent and
// enabled again if the page comes back (back button, bfcache) or Turbo reports the submission ended
// (an error response that stays on the page).
//
// Usage:
//   <form data-controller="better-together--submit-once"> ... <button type="submit">Pay</button> </form>
export default class extends Controller {
  connect() {
    this.reenable = this.reenable.bind(this)
    window.addEventListener("pageshow", this.reenable)
    this.element.addEventListener("turbo:submit-end", this.reenable)
  }

  disconnect() {
    window.removeEventListener("pageshow", this.reenable)
    this.element.removeEventListener("turbo:submit-end", this.reenable)
  }

  submit(event) {
    if (this.element.dataset.submitting === "true") {
      event.preventDefault()
      return
    }
    this.element.dataset.submitting = "true"
    this.buttons.forEach(button => {
      button.disabled = true
      button.setAttribute("aria-busy", "true")
    })
  }

  reenable() {
    delete this.element.dataset.submitting
    this.buttons.forEach(button => {
      button.disabled = false
      button.removeAttribute("aria-busy")
    })
  }

  get buttons() {
    return this.element.querySelectorAll('button[type="submit"], input[type="submit"]')
  }
}
