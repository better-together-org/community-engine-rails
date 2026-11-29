// Keeps the default-currency select to the currencies picked in the multi-select, so the default can only be one in use.
import { Controller } from '@hotwired/stimulus';

export default class extends Controller {
  static targets = ['enabled', 'primary'];

  sync() {
    const chosen = Array.from(this.enabledTarget.selectedOptions).map((option) => option.value);
    const current = this.primaryTarget.value;
    const keep = chosen.includes(current) ? current : chosen[0];

    this.primaryTarget.replaceChildren(
      ...chosen.map((code) => {
        const option = document.createElement('option');
        option.value = code;
        option.textContent = code;
        option.selected = code === keep;
        return option;
      }),
    );
  }
}
