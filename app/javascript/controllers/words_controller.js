import { Controller } from "@hotwired/stimulus"

// Chooses words in a chapter with the keyboard, as dragging does with a mouse. While the text has the keyboard, the arrow keys
// move from word to word and line to line, Shift takes in more, and Enter says they're chosen.
export default class extends Controller {
  static targets = [ "text", "status" ]

  static STEPS = {
    ArrowLeft: (words) => words.to - 1,
    ArrowRight: (words) => words.to + 1,
    ArrowUp: (words) => words.nextLine(-1),
    ArrowDown: (words) => words.nextLine(1)
  }

  // Not when it was clicked, or the arrow keys would stop scrolling for someone who's reading with a mouse.
  start({ target }) {
    if (target !== this.textTarget || !target.matches(":focus-visible")) return

    this.textTarget.toggleAttribute("data-choosing", true)
    if (this.to !== undefined) this.select()
  }

  stop() {
    this.textTarget.toggleAttribute("data-choosing", false)
    this.statusTarget.textContent = ""
  }

  press(event) {
    if (!this.textTarget.hasAttribute("data-choosing") || event.target !== this.textTarget) return
    if (event.altKey || event.ctrlKey || event.metaKey) return

    const step = this.constructor.STEPS[event.key]
    if (step) {
      event.preventDefault()
      this.move(step, event.shiftKey)
    } else if (event.key === "Enter" && this.to !== undefined) {
      event.preventDefault()
      this.dispatch("chosen")
    }
  }

  // Starts from the top of the window, the first time or after scrolling away.
  move(step, extend) {
    if (this.words.length === 0) return

    if (this.to === undefined || (!extend && !this.inView(this.to))) this.from = this.to = this.firstInView()
    else this.to = Math.min(Math.max(step(this), 0), this.words.length - 1)
    if (!extend) this.from = this.to
    this.select()
  }

  select() {
    const [ first, last ] = [ this.from, this.to ].sort((a, b) => a - b)
    const range = this.rangeFor(first, last)
    getSelection().setBaseAndExtent(range.startContainer, range.startOffset, range.endContainer, range.endOffset)

    const { top, bottom } = this.rectOf(this.to)
    if (top < innerHeight * 0.1 || bottom > innerHeight * 0.85) scrollBy({ top: top - innerHeight / 2 })

    const word = (index) => this.rangeFor(index, index).toString()
    this.statusTarget.textContent = first === last ? word(first) : `${last - first + 1} words, from ${word(first)} to ${word(last)}`
  }

  // The word nearest to straight above or below. At the first or last line, the one it's on.
  nextLine(direction) {
    const middle = ({ left, right }) => (left + right) / 2
    const now = this.rectOf(this.to)
    let nearest = this.to
    let line

    for (let index = this.to + direction; index >= 0 && index < this.words.length; index += direction) {
      const rect = this.rectOf(index)
      if (Math.abs(rect.bottom - now.bottom) < now.height / 2) continue
      if (line && Math.abs(rect.bottom - line.bottom) >= line.height / 2) break
      if (!line || Math.abs(middle(rect) - middle(now)) < Math.abs(middle(this.rectOf(nearest)) - middle(now))) nearest = index
      line ||= rect
    }
    return nearest
  }

  firstInView() {
    let [ low, high ] = [ 0, this.words.length - 1 ]
    while (low < high) {
      const middle = Math.floor((low + high) / 2)
      if (this.rectOf(middle).top < 0) low = middle + 1
      else high = middle
    }
    return low
  }

  inView(index) {
    const { top, bottom } = this.rectOf(index)
    return bottom > 0 && top < innerHeight
  }

  rectOf(index) {
    return this.rangeFor(index, index).getClientRects()[0]
  }

  rangeFor(first, last) {
    const range = document.createRange()
    range.setStart(...this.words[first].start)
    range.setEnd(...this.words[last].end)
    return range
  }

  // Where each word starts and ends: a piece of the page's text, and how far into it. A word can be in more than one piece, if
  // only some of it is in italics.
  get words() {
    return this.foundWords ||= this.findWords()
  }

  findWords() {
    const walker = document.createTreeWalker(this.textTarget, NodeFilter.SHOW_TEXT)
    const nodes = []
    let length = 0
    while (walker.nextNode()) {
      nodes.push({ node: walker.currentNode, start: length })
      length += walker.currentNode.length
    }

    let current = 0
    const place = (offset, isEnd) => {
      while (current < nodes.length - 1 && (isEnd ? nodes[current + 1].start < offset : nodes[current + 1].start <= offset)) current++
      return [ nodes[current].node, offset - nodes[current].start ]
    }
    return [ ...new Intl.Segmenter("en", { granularity: "word" }).segment(this.textTarget.textContent) ]
      .filter(({ isWordLike }) => isWordLike)
      .map(({ index, segment }) => ({ start: place(index), end: place(index + segment.length, true) }))
  }
}
