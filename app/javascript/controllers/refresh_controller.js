import { Controller } from "@hotwired/stimulus"

// Loads the page again after two seconds, and keeps going for as long as the page still has an element
// with data-controller="refresh".
export default class extends Controller {
  connect() {
    this.schedule()
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  // Also called each time the page has loaded, because Turbo keeps this element if it's still there.
  schedule() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => Turbo.visit(window.location.href, { action: "replace" }), 2000)
  }
}
