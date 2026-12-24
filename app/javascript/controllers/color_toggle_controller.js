import { Controller } from "@hotwired/stimulus"

// Switches between light and dark at once, and saves it without leaving the page. If it can't be saved, it switches back.
export default class extends Controller {
  static targets = [ "form" ]

  async save(event) {
    event.preventDefault()
    const form = event.currentTarget
    const before = this.element.dataset.scheme

    this.show(form.dataset.to)
    // The button that was pressed is hidden now, so the keyboard goes to the one in its place.
    this.formTargets.find((other) => other !== form).querySelector("button").focus()

    if (!await this.saved(form)) this.show(before)
  }

  async saved(form) {
    try {
      const response = await fetch(form.action, { method: "POST", body: new FormData(form), headers: { Accept: "application/json" } })
      return response.status === 204
    } catch {
      return false
    }
  }

  show(scheme) {
    this.element.dataset.scheme = scheme
    document.querySelector("meta[name=color-scheme]").content = scheme
    // The same choice, if this is the profile page.
    document.querySelectorAll("[type=radio][name='user[color_scheme]']").forEach((radio) => { radio.checked = radio.value === scheme })
    // Turbo's copies of earlier pages, for the Back button, still have the old colors.
    window.Turbo.cache.clear()
  }
}
