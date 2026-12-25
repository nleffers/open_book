import { Controller } from "@hotwired/stimulus"

// Shows how long ago something was, such as "1 hour ago", and exactly when in a tooltip, in the time zone of whoever's looking.
export default class extends Controller {
  static targets = [ "button", "time", "tooltip" ]

  static AGO = new Intl.RelativeTimeFormat("en-US")
  static EXACT = new Intl.DateTimeFormat("en-US", { dateStyle: "medium", timeStyle: "short" })

  static MINUTE = 60
  static DAY = 24 * 60 * 60
  // In seconds, from the longest.
  static UNITS = [ [ "year", 365 * this.DAY ], [ "month", 365 / 12 * this.DAY ], [ "day", this.DAY ], [ "hour", 60 * 60 ], [ "minute", this.MINUTE ] ]

  connect() {
    this.tooltipTarget.hidden = true
    this.tooltipTarget.textContent = this.constructor.EXACT.format(this.date)
    this.update()
    this.timer = setInterval(() => this.update(), this.constructor.MINUTE * 1000)
  }

  disconnect() {
    clearInterval(this.timer)
    this.stopFollowing()
  }

  update() {
    this.timeTarget.textContent = this.ago
    // The tooltip can't be described by its id, because the comment box shows a copy of each comment.
    this.buttonTarget.setAttribute("aria-label", `${this.ago}, ${this.tooltipTarget.textContent}`)
  }

  show() {
    this.tooltipTarget.hidden = false
    this.place()
    addEventListener("scroll", this.place, { capture: true })
    addEventListener("pointerdown", this.pressedElsewhere)
    addEventListener("keydown", this.pressedEscape)
  }

  hide() {
    this.tooltipTarget.hidden = true
    this.stopFollowing()
  }

  // The pointer left, but someone may have got here with the keyboard.
  leave() {
    if (!this.buttonTarget.matches(":focus-visible")) this.hide()
  }

  // Only the tooltip, the first time, and not the comment box as well.
  dismiss(event) {
    if (this.tooltipTarget.hidden) return

    event.stopPropagation()
    this.hide()
  }

  stopFollowing() {
    removeEventListener("scroll", this.place, { capture: true })
    removeEventListener("pointerdown", this.pressedElsewhere)
    removeEventListener("keydown", this.pressedEscape)
  }

  pressedElsewhere = ({ target }) => {
    if (!this.element.contains(target)) this.hide()
  }

  // While the pointer is on it, and the keyboard is somewhere else.
  pressedEscape = ({ key }) => {
    if (key === "Escape") this.hide()
  }

  // Beside the words, where it covers nothing, or above them if there's no room. It's placed in the window, because the list of
  // comments scrolls and would cut it off. It touches the words, so the pointer can move onto it.
  place = () => {
    const { left, right, top, height } = this.buttonTarget.getBoundingClientRect()
    const { offsetWidth, offsetHeight, style } = this.tooltipTarget
    const room = document.documentElement.clientWidth - offsetWidth
    const beside = right <= room
    style.left = `${beside ? right : Math.max(0, Math.min(left, room))}px`
    style.top = `${beside ? top + (height - offsetHeight) / 2 : top - offsetHeight}px`
  }

  get date() {
    return new Date(this.timeTarget.dateTime)
  }

  get ago() {
    const seconds = (Date.now() - this.date) / 1000
    const [ unit, length ] = this.constructor.UNITS.find(([ , length ]) => seconds >= length) || []
    return unit ? this.constructor.AGO.format(-Math.floor(seconds / length), unit) : "less than a minute ago"
  }
}
