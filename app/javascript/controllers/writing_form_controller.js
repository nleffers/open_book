import { Controller } from "@hotwired/stimulus"

// Asks what's in a Word file once one is chosen, unless it goes in a draft that's already there.
export default class extends Controller {
  static targets = [ "file", "current", "question" ]

  connect() {
    this.update()
  }

  update() {
    const word = this.fileTarget.value.toLowerCase().endsWith(".docx")
    const asked = word && !(this.hasCurrentTarget && this.currentTarget.checked)
    this.questionTarget.hidden = !asked
    this.questionTarget.querySelector("select").disabled = !asked
  }
}
