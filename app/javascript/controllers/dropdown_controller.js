import { Controller } from "@hotwired/stimulus"

// Closes a <details> menu. The browser opens it, and closes it from its own button.
export default class extends Controller {
  close() {
    this.element.open = false
  }

  closeFromOutside(event) {
    if (!this.element.contains(event.target)) this.close()
  }

  // Puts the keyboard back on the menu's button, since what it was on is now hidden.
  closeWithEscape() {
    if (!this.element.open) return

    this.close()
    this.element.querySelector("summary").focus()
  }
}
