import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "hiddenInput", "toggle", "preview", "swatch"]

  connect() {
    this.updateToggleState();
    // Controllers load on demand; this marks the field as working.
    this.element.dataset.ready = "true";
  }

  toggle() {
    if (this.toggleTarget.checked) {
      this.enableColorPicker();
    } else {
      this.disableColorPicker();
    }
  }

  enableColorPicker() {
    this.inputTarget.disabled = false;
    this.updateColor(); // Sync hidden input with the current color
  }

  disableColorPicker() {
    this.inputTarget.disabled = true;
    this.hiddenInputTarget.value = ''; // Clear the hidden input
    this.showColor();
  }

  updateColor() {
    if (this.toggleTarget.checked) {
      this.hiddenInputTarget.value = this.inputTarget.value; // Set hidden input to selected color
      this.showColor();
    }
  }

  updateToggleState() {
    if (this.hiddenInputTarget.value === '') {
      this.toggleTarget.checked = false;
      this.disableColorPicker();
    } else {
      // Show the stored value as it is; copying the picker here would replace a refused value with black.
      this.toggleTarget.checked = true;
      this.inputTarget.disabled = false;
      this.showColor();
    }
  }

  // A hex code typed into the visible field switches the colour on and moves the picker to match.
  typed() {
    const color = this.hiddenInputTarget.value.trim();
    if (this.isHex(color)) {
      this.toggleTarget.checked = true;
      this.inputTarget.disabled = false;
      this.inputTarget.value = color.toLowerCase();
    }
    this.showColor();
  }

  choose(event) {
    this.hiddenInputTarget.value = event.params.color;
    this.typed();
  }

  // Updates the optional preview chip and swatches.
  showColor() {
    const color = this.hiddenInputTarget.value.trim();
    const valid = this.isHex(color);

    if (this.hasPreviewTarget) {
      this.previewTarget.style.backgroundColor = valid ? color : "";
      this.previewTarget.style.color = valid ? this.textColorFor(color) : "";
      this.previewTarget.classList.toggle("text-bg-secondary", !valid);
    }
    this.swatchTargets.forEach((swatch) => {
      swatch.setAttribute("aria-pressed", valid && swatch.dataset.color.toLowerCase() === color.toLowerCase());
    });
  }

  isHex(color) {
    return /^#[0-9a-fA-F]{6}$/.test(color);
  }

  // The same rule as BetterTogether::ColorContrast: whichever of white or near-black reads better,
  // and pure black where neither reaches 4.5:1.
  textColorFor(background) {
    const contrast = (first, second) => {
      const [light, dark] = [this.luminance(first), this.luminance(second)].sort((a, b) => b - a);
      return (light + 0.05) / (dark + 0.05);
    };
    const best = contrast(background, "#ffffff") >= contrast(background, "#111111") ? "#ffffff" : "#111111";
    return contrast(background, best) >= 4.5 ? best : "#000000";
  }

  luminance(hex) {
    const [red, green, blue] = hex.slice(1).match(/../g).map((pair) => {
      const value = parseInt(pair, 16) / 255;
      return value <= 0.03928 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
    });
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
  }
}
