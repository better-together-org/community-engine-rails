import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["container", "template"]
  // Rows that hold their own nested rows need a placeholder of their own.
  static values = { placeholder: { type: String, default: "NEW_RECORD" } }

  add(event) {
    event.preventDefault()
    const content = this.templateTarget.innerHTML.replaceAll(this.placeholderValue, new Date().getTime())
    this.containerTarget.insertAdjacentHTML('beforeend', content)
  }

  remove(event) {
    event.preventDefault()
    const item = event.target.closest('.nested-fields')
    if (item.dataset.newRecord === 'true') {
      item.remove()
    } else {
      item.querySelector('input[name*="_destroy"]').value = '1'
      item.style.display = 'none'
    }
  }
}
