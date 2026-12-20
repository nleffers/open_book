import { Controller } from "@hotwired/stimulus"

// One checkbox that ticks or unticks all the others.
export default class extends Controller {
  static targets = [ "all", "checkbox" ]

  connect() {
    this.update()
  }

  toggle() {
    this.checkboxTargets.forEach((checkbox) => checkbox.checked = this.allTarget.checked)
  }

  update() {
    this.allTarget.checked = this.checkboxTargets.every((checkbox) => checkbox.checked)
  }
}
