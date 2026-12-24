import { Controller } from "@hotwired/stimulus"

// Changes the text size at once, and saves it without leaving the page. If it can't be saved, it changes back.
export default class extends Controller {
  static targets = [ "button" ]

  async save(event) {
    event.preventDefault()
    const form = event.currentTarget
    const before = document.body.dataset.textSize
    const size = form.querySelector("button").dataset.size

    this.show(size)
    // One at a time, so the last one pressed is the last one saved.
    this.saving = Promise.resolve(this.saving).then(() => this.saved(form))
    if (!await this.saving && document.body.dataset.textSize === size) this.show(before)
  }

  async saved(form) {
    try {
      const response = await fetch(form.action, { method: "POST", body: new FormData(form), headers: { Accept: "application/json" } })
      return response.status === 204
    } catch {
      return false
    }
  }

  show(size) {
    document.body.dataset.textSize = size
    // The books on the shelf animate any change, which is only meant for pulling one out.
    document.getAnimations().forEach((animation) => animation.finish())
    this.buttonTargets.forEach((button) => button.setAttribute("aria-pressed", button.dataset.size === size))
    // Turbo's copies of earlier pages, for the Back button, still have the old size.
    window.Turbo.cache.clear()
  }
}
