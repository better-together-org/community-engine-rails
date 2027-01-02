import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "container",
    "template",
    "entry",
    "contributorTypeRadio",
    "personSelect",
    "personWrapper",
    "robotSelect",
    "robotWrapper",
    "authorTypeInput",
    "removeButton"
  ]

  connect() {
    this.initializeEntries()
  }

  add(event) {
    event.preventDefault()

    const content = this.templateTarget.innerHTML.replace(/NEW_RECORD/g, Date.now().toString())
    this.containerTarget.insertAdjacentHTML("beforeend", content)

    const entries = this.containerTarget.querySelectorAll('[data-better_together--contribution-assignments-target="entry"]')
    const latestEntry = entries[entries.length - 1]
    if (latestEntry) {
      this.initializeEntry(latestEntry)

      const firstRadio = latestEntry.querySelector('[data-better_together--contribution-assignments-target="contributorTypeRadio"]')
      firstRadio?.focus()
    }
  }

  remove(event) {
    event.preventDefault()

    const entry = event.target.closest('.nested-fields')
    if (!entry) return

    if (entry.dataset.newRecord === "true") {
      entry.remove()
      return
    }

    const destroyInput = entry.querySelector('input[name*="[_destroy]"]')
    if (destroyInput) {
      destroyInput.value = "1"
      entry.style.display = "none"
    }
  }

  contributorTypeChanged(event) {
    const entry = event.target.closest('.nested-fields')
    if (!entry) return

    this.initializeEntry(entry)
  }

  initializeEntries() {
    this.entryTargets.forEach((entry) => this.initializeEntry(entry))
  }

  // People are searched on demand and robots are a short fixed list, so each has its own select.
  // Only the one matching the chosen type is shown and submitted.
  initializeEntry(entry) {
    const find = (name) => entry.querySelector(`[data-better_together--contribution-assignments-target="${name}"]`)
    const activeRadio = entry.querySelector('[data-better_together--contribution-assignments-target="contributorTypeRadio"]:checked') || find("contributorTypeRadio")
    const authorTypeInput = find("authorTypeInput")
    const personSelect = find("personSelect")
    const robotSelect = find("robotSelect")
    if (!activeRadio || !authorTypeInput || !personSelect || !robotSelect) return

    activeRadio.checked = true
    authorTypeInput.value = activeRadio.value

    const robot = activeRadio.value === "BetterTogether::Robot"
    personSelect.disabled = robot
    robotSelect.disabled = !robot
    find("personWrapper")?.classList.toggle("d-none", robot)
    find("robotWrapper")?.classList.toggle("d-none", !robot)
  }
}
