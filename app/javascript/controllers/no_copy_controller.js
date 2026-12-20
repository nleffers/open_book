import { Controller } from "@hotwired/stimulus"

// Cancels copying and the right-click menu. Text can still be selected.
export default class extends Controller {
  cancel(event) {
    event.preventDefault()
  }
}
