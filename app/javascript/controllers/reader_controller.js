import { Controller } from "@hotwired/stimulus"

// Reads a chapter full screen, from the place someone was at, and goes back to the place they got to. On a phone or tablet the text
// is in columns as wide as the screen, which are the pages, and swiping scrolls from one to the next.
//
// A place is a position in the chapter's text: which piece of text it's in, and how far into it. The copy here has the same pieces.
export default class extends Controller {
  static targets = [ "button", "dialog", "window", "copy" ]

  // Kept from one chapter to the next, because Turbo doesn't load the page's scripts again.
  static reading = false
  // Space above the line it goes to.
  static MARGIN = 24
  static SETTLE_TIME = 1000

  connect() {
    // If this is Turbo's copy of the page, for the Back button, it was made while this was open.
    this.dialogTarget.removeAttribute("open")
    if (this.constructor.reading) this.show(null)
  }

  // Gone from the page: to another chapter, which opens it again, or to somewhere else.
  disconnect() {
    clearTimeout(this.settleTimer)
    if (!document.querySelector("[data-controller~=reader]")) this.leave()
  }

  open() {
    this.constructor.reading = true
    // An iPhone can't, so there it only fills the browser's window. It can also be refused.
    document.documentElement.requestFullscreen?.().catch(() => {})
    this.show(this.firstInView(this.piecesOf(this.text), "top"))
  }

  show(place) {
    this.place = place
    this.before = place ? scrollY : 0
    this.copyTarget.replaceChildren(...this.text.cloneNode(true).childNodes)
    this.pieces = this.piecesOf(this.copyTarget)
    this.dialogTarget.showModal()
    this.layOut()
    this.moved = false
  }

  close() {
    this.dialogTarget.close()
  }

  // However it was closed: the button, or Esc.
  closed() {
    this.leave()
    this.goInPage()
    // The window takes a moment to go back to its own size, and lines are different lengths until it does.
    this.settling = true
    clearTimeout(this.settleTimer)
    this.settleTimer = setTimeout(() => this.settling = false, this.constructor.SETTLE_TIME)
    // The page is a different one from where it was opened, if someone went on to another chapter.
    if (document.activeElement === document.body) this.buttonTarget.focus({ preventScroll: true })
  }

  leave() {
    this.constructor.reading = false
    if (document.fullscreenElement) document.exitFullscreen()
  }

  // Esc leaves full screen without telling the page, and an iPad has its own ways out.
  fullscreenChanged() {
    if (!document.fullscreenElement && this.dialogTarget.open) this.close()
  }

  scrolled() {
    // Not when it was this that scrolled, or the place would slip back to the start of its page each time.
    if (this.position === this.wentTo) return

    this.moved = true
    this.wentTo = null
    this.place = this.firstInView(this.pieces, this.inPages ? "left" : "top")
  }

  resized() {
    if (this.dialogTarget.open) this.layOut()
    else if (this.settling) this.goInPage()
  }

  layOut() {
    this.markPages()
    this.go()
  }

  // Something for each page to settle on, because only Chrome can settle on a column by itself.
  markPages() {
    this.windowTarget.querySelectorAll(".reader-page").forEach((page) => page.remove())
    if (!this.inPages) return

    const { scrollWidth, clientWidth } = this.windowTarget
    for (let number = 0; number < Math.ceil((scrollWidth - 1) / clientWidth); number++) {
      const page = document.createElement("span")
      page.className = "reader-page"
      page.style.left = `${number * 100}%`
      this.windowTarget.append(page)
    }
  }

  go() {
    const { windowTarget } = this
    const rect = this.atStart ? null : this.rectOf(this.pieces, this.place)

    if (this.inPages) {
      const width = windowTarget.clientWidth
      windowTarget.scrollLeft = rect ? Math.floor((rect.left + windowTarget.scrollLeft) / width) * width : 0
    } else {
      windowTarget.scrollTop = rect ? rect.top + windowTarget.scrollTop - this.constructor.MARGIN : 0
    }
    this.wentTo = this.position
  }

  // Exactly where the page was, if they didn't read any further.
  goInPage() {
    const place = () => this.atStart ? 0 : this.rectOf(this.piecesOf(this.text), this.place).top + scrollY - this.constructor.MARGIN
    scrollTo({ top: this.moved ? place() : this.before })
  }

  get text() {
    return this.element.querySelector("article")
  }

  get inPages() {
    return matchMedia("(pointer: coarse)").matches
  }

  get position() {
    return this.windowTarget.scrollLeft + this.windowTarget.scrollTop
  }

  // At the start, the title should be in view too.
  get atStart() {
    return !this.place || (this.place.piece === 0 && this.place.offset === 0)
  }

  // The first place that isn't past the window's top, or its left side. The text is in order, so each look halves what's left.
  firstInView(pieces, side) {
    if (pieces.length === 0) return null

    const first = (length, place) => {
      let [ low, high ] = [ 0, length - 1 ]
      while (low < high) {
        const middle = Math.floor((low + high) / 2)
        if (this.rectOf(pieces, place(middle))[side] > -1) high = middle
        else low = middle + 1
      }
      return low
    }
    const lengthOf = (piece) => pieces[piece].data.trimEnd().length
    const piece = first(pieces.length, (index) => ({ piece: index, offset: lengthOf(index) - 1 }))
    return { piece, offset: first(lengthOf(piece), (offset) => ({ piece, offset })) }
  }

  // Of the next letter, if it's at a space, because a space at the end of a line isn't anywhere.
  rectOf(pieces, { piece, offset }) {
    const letter = offset + pieces[piece].data.slice(offset).search(/\S/)
    const range = document.createRange()
    range.setStart(pieces[piece], letter)
    range.setEnd(pieces[piece], letter + 1)
    return range.getBoundingClientRect()
  }

  // The text's pieces, without the empty ones between paragraphs.
  piecesOf(root) {
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT)
    const pieces = []
    while (walker.nextNode()) if (walker.currentNode.data.trim()) pieces.push(walker.currentNode)
    return pieces
  }
}
