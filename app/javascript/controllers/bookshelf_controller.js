import { Controller } from "@hotwired/stimulus"

// Pulls a book off the shelf to show its front cover, when someone points at it or tabs to it. The books after it slide along to
// make room. A tap opens the project, so there's nothing to pull out on a phone.
export default class extends Controller {
  static targets = [ "book", "front" ]

  // Listens for the pointer moving, not entering: a book that slides under a still pointer hasn't been pointed at.
  open({ currentTarget, target, type, pointerType }) {
    if (currentTarget.hasAttribute("data-open")) return
    if (pointerType === "touch") return
    if (type === "focusin" && !target.matches(":focus-visible")) return

    const position = this.bookTargets.indexOf(currentTarget)
    this.bookTargets.forEach((book, index) => {
      book.toggleAttribute("data-open", index === position)
      book.toggleAttribute("data-moved", index > position)
    })
    this.showWhole(currentTarget, this.frontTargets[position])
  }

  // In the gap between two books, the open one stays out. Closing it would slide the others back under the pointer.
  leave(event) {
    const { top, bottom } = event.currentTarget.getBoundingClientRect()
    const { left } = this.bookTargets[0].getBoundingClientRect()
    const { right } = this.bookTargets.at(-1).getBoundingClientRect()
    const amongBooks = event.clientX >= left && event.clientX < right && event.clientY >= top && event.clientY < bottom

    if (!amongBooks) this.close(event)
  }

  close({ currentTarget }) {
    // Another book is out already. Clicking it takes the focus off this one, and closing it then would make the click miss.
    if (this.bookTargets.includes(currentTarget) && !currentTarget.hasAttribute("data-open")) return

    this.bookTargets.forEach((book) => {
      book.removeAttribute("data-open")
      book.removeAttribute("data-moved")
    })
  }

  // Scrolls the shelf if the cover would be cut off at either end of it.
  showWhole(book, front) {
    const { scrollLeft, clientWidth } = this.element
    const left = book.offsetLeft
    const right = left + front.offsetWidth

    if (left < scrollLeft) this.element.scrollTo({ left })
    else if (right > scrollLeft + clientWidth) this.element.scrollTo({ left: right - clientWidth })
  }
}
