import { Controller } from "@hotwired/stimulus"

// Highlights the passages that have comments, and shows a passage's comments in a box when someone hovers over it
// (or taps it on a phone), or selects some text to comment on. With the keyboard, each passage has a button that only
// screen readers can see, and words_controller.js selects text.
//
// A passage is a start and end position, counted in characters of the chapter's text. Comments on exactly the same
// words share a passage, and so a box.
export default class extends Controller {
  static targets = [ "text", "passages", "status", "comment", "unread", "box", "list", "full", "form", "startOffset", "endOffset", "body" ]
  // viewer is the reader's readership id, and empty for the writer. readUrl is only there for the writer.
  static values = { maxOverlapping: Number, viewer: String, readUrl: String }

  // How long the box waits after the pointer leaves, so crossing a gap on the way to it doesn't close it.
  static CLOSE_DELAY = 300
  // How long a selection has to stay still before the box opens, so it doesn't open in the middle of a drag.
  static SELECT_DELAY = 250

  // Stimulus connects targets before it calls connect(), so everything they need is made here.
  initialize() {
    this.passages = new Map()
    // Turbo's copy of the page, for the Back button, has the buttons in it already.
    this.passagesTarget.replaceChildren()
    this.supported = "highlights" in CSS
    if (!this.supported) return

    // Overlapping passages go in different layers. Each layer is a see-through colour, so the overlap is darker.
    this.layers = this.makeLayers()
    this.unreadLayers = this.makeLayers()
    this.active = new Highlight()
    this.active.priority = 1
  }

  makeLayers() {
    return Array.from({ length: this.maxOverlappingValue }, () => new Highlight())
  }

  connect() {
    if (this.supported) {
      this.layers.forEach((layer, index) => CSS.highlights.set(`comment-${index + 1}`, layer))
      this.unreadLayers.forEach((layer, index) => CSS.highlights.set(`comment-unread-${index + 1}`, layer))
      CSS.highlights.set("comment-active", this.active)
    }
    this.openLinkedComment()
  }

  disconnect() {
    clearTimeout(this.closeTimer)
    clearTimeout(this.selectTimer)
    if (!this.supported) return

    this.layers.forEach((_, index) => {
      CSS.highlights.delete(`comment-${index + 1}`)
      CSS.highlights.delete(`comment-unread-${index + 1}`)
    })
    CSS.highlights.delete("comment-active")
  }

  // Comments

  // Called for each comment on the page when it loads, and for each one added later.
  commentTargetConnected(element) {
    const start = Number(element.dataset.startOffset)
    const end = Number(element.dataset.endOffset)
    const key = `${start}-${end}`
    let passage = this.passages.get(key)

    if (!passage) {
      // The first comment on new words: the box someone is typing in already has this passage open.
      if (this.open && this.open.start === start && this.open.end === end) {
        passage = this.open
      } else {
        const range = this.rangeFor(start, end)
        if (!range) return
        passage = { start, end, range, comments: [] }
      }

      this.passages.set(key, passage)
      this.addButton(passage)
    }

    passage.comments.push(element)
    this.paint()
    this.nameButton(passage)
    if (this.open === passage) {
      this.markRead(passage)
      this.addToList(element, { scroll: true })
    }
  }

  commentTargetDisconnected(element) {
    const key = `${element.dataset.startOffset}-${element.dataset.endOffset}`
    const passage = this.passages.get(key)
    if (!passage) return

    passage.comments = passage.comments.filter((comment) => comment !== element)
    this.nameButton(passage)
    if (passage.comments.length === 0) {
      this.passages.delete(key)
      this.paint()
      this.removeButton(passage)
      // Its comments were all deleted, so there's nothing left to show, unless someone is typing a new one.
      if (this.open === passage && !this.bodyTarget.value) this.close()
    }
  }

  // Unread comments, for the writer. Each has a marker in it, which goes once it's been read, or deleted.

  unreadIn({ comments }) {
    return comments.filter((comment) => comment.querySelector("[data-passage-target=unread]"))
  }

  unreadTargetDisconnected() {
    this.paint()
    this.passages.forEach((passage) => this.nameButton(passage))
  }

  // If it can't be saved, they're unread again the next time the page opens.
  async markRead(passage) {
    const unread = this.unreadIn(passage)
    if (!this.readUrlValue || unread.length === 0) return

    const body = new FormData()
    unread.forEach((comment) => {
      body.append("comment_ids[]", comment.id.replace("comment_", ""))
      comment.querySelector("[data-passage-target=unread]").remove()
    })
    // Turbo's copies of earlier pages, for the Back button, still have them unread.
    window.Turbo.cache.clear()
    const token = document.querySelector("meta[name=csrf-token]")?.content
    await fetch(this.readUrlValue, { method: "PATCH", body, headers: { "X-CSRF-Token": token }, keepalive: true }).catch(() => {})
  }

  // Puts each passage in the first layer where it doesn't overlap another. Passages that only touch don't overlap.
  paint() {
    if (!this.supported) return

    for (const layer of [ ...this.layers, ...this.unreadLayers ]) layer.clear()
    const layerEnds = this.layers.map(() => -1)

    for (const passage of this.passagesInOrder) {
      let index = layerEnds.findIndex((end) => end <= passage.start)
      if (index === -1) index = layerEnds.length - 1
      layerEnds[index] = passage.end
      const layers = this.unreadIn(passage).length > 0 ? this.unreadLayers : this.layers
      layers[index].add(passage.range)
    }
  }

  get passagesInOrder() {
    return [ ...this.passages.values() ].sort((a, b) => a.start - b.start || b.end - a.end)
  }

  // The keyboard's way to a passage: a list of buttons, in the order of the text

  addButton(passage) {
    passage.button = document.createElement("button")
    passage.button.type = "button"
    passage.button.dataset.action = "focus->passage#point blur->passage#stopPointing click->passage#read"

    const passages = this.passagesInOrder
    const next = passages[passages.indexOf(passage) + 1]
    const item = document.createElement("li")
    item.append(passage.button)
    this.passagesTarget.insertBefore(item, next ? next.button.parentElement : null)
  }

  nameButton(passage) {
    const { button, range, comments } = passage
    const words = range.toString().replace(/\s+/g, " ")
    const unread = this.unreadIn(passage).length
    button.textContent = `“${words.length > 80 ? `${words.slice(0, 80)}…` : words}”, ${comments.length} ${comments.length === 1 ? "comment" : "comments"}${unread > 0 ? `, ${unread} unread` : ""}`
  }

  removeButton({ button }) {
    const focused = button === document.activeElement
    button.parentElement.remove()
    if (focused) this.textTarget.focus({ preventScroll: true })
  }

  passageOf(button) {
    return this.passagesInOrder.find((passage) => passage.button === button)
  }

  // The button can't be seen, so its passage shows where the keyboard is.
  point({ currentTarget }) {
    const { range } = this.passageOf(currentTarget)
    const { top, bottom } = range.getBoundingClientRect()
    if (top < 0 || bottom > innerHeight) scrollBy({ top: top - innerHeight / 3 })
    if (this.supported) {
      this.active.clear()
      this.active.add(range)
    }
  }

  stopPointing() {
    if (!this.open && this.supported) this.active.clear()
  }

  read({ currentTarget }) {
    this.show(this.passageOf(currentTarget), { pinned: true })
    this.returnTo = currentTarget
    this.boxTarget.focus({ preventScroll: true })
  }

  // From a link to one comment, which ends in its id, such as #comment_12. Opens its passage's box, as its button does.
  openLinkedComment() {
    const comment = this.commentTargets.find(({ id }) => `#${id}` === window.location.hash)
    const passage = [ ...this.passages.values() ].find(({ comments }) => comments.includes(comment))
    if (!passage) return

    this.point({ currentTarget: passage.button })
    this.read({ currentTarget: passage.button })
  }

  // Hovering and tapping

  hover(event) {
    if (this.editing || this.slidUnderPointer(event)) return
    const passage = this.passageAt(event.clientX, event.clientY)

    if (passage) {
      clearTimeout(this.closeTimer)
      if (passage !== this.open) this.show(passage)
    } else if (this.open && !this.pinned && !this.pointerOnOpenPassage(event)) {
      this.closeSoon()
    }
  }

  // The keyboard scrolled the page, and the pointer hasn't moved.
  slidUnderPointer({ isTrusted, movementX, movementY }) {
    return isTrusted && movementX === 0 && movementY === 0
  }

  // Phones have no hover, so a tap does the same. A tap that ends a selection is left to select().
  tap(event) {
    if (!window.getSelection().isCollapsed) return

    const passage = this.passageAt(event.clientX, event.clientY)
    if (passage) this.show(passage)
  }

  // Where passages overlap, the smallest one under the pointer.
  passageAt(x, y) {
    let found = null
    for (const passage of this.passages.values()) {
      if (!this.covers(passage.range, x, y)) continue
      if (!found || passage.end - passage.start < found.end - found.start) found = passage
    }
    return found
  }

  covers(range, x, y) {
    return [ ...range.getClientRects() ].some((rect) => x >= rect.left && x <= rect.right && y >= rect.top && y <= rect.bottom)
  }

  pointerOnOpenPassage(event) {
    return this.open && this.covers(this.open.range, event.clientX, event.clientY)
  }

  // Selecting

  select() {
    clearTimeout(this.selectTimer)
    // Someone is still choosing words with the keyboard, and presses Enter when they're done.
    if (this.textTarget.hasAttribute("data-choosing")) return

    this.selectTimer = setTimeout(() => this.selected(), this.constructor.SELECT_DELAY)
  }

  chosen() {
    this.selected()
    this.returnTo = this.textTarget
    if (this.formTarget.hidden) this.boxTarget.focus({ preventScroll: true })
  }

  selected() {
    const selection = window.getSelection()
    if (!selection || selection.rangeCount === 0 || selection.isCollapsed) return

    const range = selection.getRangeAt(0)
    if (!this.textTarget.contains(range.commonAncestorContainer)) return

    const start = this.calculateOffset(range.startContainer, range.startOffset)
    const end = this.calculateOffset(range.endContainer, range.endOffset)
    if (start === end) return

    const passage = this.passages.get(`${start}-${end}`) || { start, end, range: range.cloneRange(), comments: [] }
    this.show(passage, { pinned: true, full: !this.passages.has(`${start}-${end}`) && this.wouldBeTooMany(start, end) })
    if (!this.formTarget.hidden) this.bodyTarget.focus()
  }

  calculateOffset(node, offset) {
    const preSelectionRange = document.createRange()
    preSelectionRange.selectNodeContents(this.textTarget)
    preSelectionRange.setEnd(node, offset)
    return preSelectionRange.toString().length
  }

  // The same rule as Comment#not_too_many_overlapping_passages, so the person finds out before they type.
  wouldBeTooMany(start, end) {
    const overlapping = [ ...this.passages.values() ].filter((passage) => passage.start < end && passage.end > start)
    const changes = [ ...overlapping, { start, end } ]
      .flatMap((passage) => [ [ passage.start, 1 ], [ passage.end, -1 ] ])
      .sort((a, b) => a[0] - b[0] || a[1] - b[1])

    let now = 0
    let most = 0
    for (const [ , change ] of changes) {
      now += change
      most = Math.max(most, now)
    }
    return most > this.maxOverlappingValue
  }

  // The box

  show(passage, { pinned = false, full = false } = {}) {
    clearTimeout(this.closeTimer)
    this.open = passage
    this.pinned = pinned
    this.returnTo = null
    this.markRead(passage)

    this.listTarget.replaceChildren()
    passage.comments.forEach((comment) => this.addToList(comment))
    this.fullTarget.hidden = !full
    this.formTarget.hidden = full
    this.startOffsetTarget.value = passage.start
    this.endOffsetTarget.value = passage.end

    if (this.supported) {
      this.active.clear()
      this.active.add(passage.range)
    }

    this.boxTarget.hidden = false
    this.place(passage.range)
    this.listTarget.scrollTop = this.listTarget.scrollHeight
  }

  // A copy, so the original stays in the hidden list for the next time the box opens.
  addToList(comment, { scroll = false } = {}) {
    const copy = comment.cloneNode(true)
    copy.removeAttribute("id")
    copy.removeAttribute("data-passage-target")
    copy.querySelector("[data-passage-target=unread]")?.remove()
    // People can only edit and delete their own comments, and only vote on or report other people's. A new comment comes in the
    // same broadcast for everyone, with both sets of buttons, so the wrong ones are taken off here. The server checks too.
    const own = copy.dataset.readershipId === this.viewerValue
    copy.querySelectorAll(own ? "[data-vote-buttons], [data-report-link]" : "[data-own-buttons]").forEach((buttons) => buttons.remove())
    this.listTarget.append(copy)
    if (scroll) {
      this.listTarget.scrollTop = this.listTarget.scrollHeight
      this.statusTarget.textContent = `New comment from ${copy.querySelector("strong").textContent}`
    }
  }

  // Above the passage or below it, whichever side has more room in the window, and kept inside the page's width. It only
  // goes above if there's room on the page for a full list of comments, because nobody could scroll up past the page's top.
  place(range) {
    const rects = range.getClientRects()
    const first = rects[0] || range.getBoundingClientRect()
    const last = rects[rects.length - 1] || first
    const area = this.element.getBoundingClientRect()
    const { offsetWidth: width, offsetHeight: height, style } = this.boxTarget
    const tallest = height - this.listTarget.offsetHeight + parseFloat(getComputedStyle(this.listTarget).maxHeight)

    const moreRoomAbove = first.top > window.innerHeight - last.bottom
    const above = moreRoomAbove && first.top + window.scrollY > tallest
    const line = above ? first : last

    // Held by its bottom edge when it's above, so it grows upwards, not over the passage.
    style.top = above ? "auto" : `${last.bottom - area.top + 4}px`
    style.bottom = above ? `${area.bottom - first.top + 4}px` : "auto"
    style.left = `${Math.max(0, Math.min(line.left - area.left, area.width - width))}px`
  }

  // Brings a comment's edit form into view when it opens, down to its Save button, with the cursor in it.
  edit({ currentTarget: details }) {
    if (!details.open) return

    details.querySelector("textarea").focus()
    details.scrollIntoView({ block: "nearest" })
  }

  // Whether a comment's edit form is open. Moving the pointer doesn't change the box then, or the edit would be lost.
  get editing() {
    return this.listTarget.querySelector("details[open]") !== null
  }

  keepOpen() {
    clearTimeout(this.closeTimer)
  }

  closeSoon() {
    if (!this.open || this.pinned) return

    clearTimeout(this.closeTimer)
    this.closeTimer = setTimeout(() => {
      if (!this.editing && !this.boxTarget.contains(document.activeElement)) this.close()
    }, this.constructor.CLOSE_DELAY)
  }

  close() {
    clearTimeout(this.closeTimer)
    const { returnTo } = this
    const focusWasHere = document.activeElement === document.body || this.boxTarget.contains(document.activeElement)
    this.open = null
    this.pinned = false
    this.returnTo = null
    this.boxTarget.hidden = true
    this.statusTarget.textContent = ""
    if (this.supported) this.active.clear()

    // Back to where the keyboard opened it from. The passage's button is gone if its comments are.
    if (returnTo && focusWasHere) (returnTo.isConnected ? returnTo : this.textTarget).focus({ preventScroll: true })
  }

  // Tabbing out of the box closes it, so it doesn't cover what comes next.
  leave({ key }) {
    if (key !== "Tab") return

    setTimeout(() => {
      if (!this.open || this.boxTarget.contains(document.activeElement)) return
      this.returnTo = null
      this.close()
    })
  }

  // Sending a form in the box replaces the button that was pressed. For someone using the keyboard, it goes to what took its
  // place, or they'd be back at the top of the page.

  sending({ detail: { formSubmission: { submitter } } }) {
    this.sent = this.returnTo && { submitter, comment: submitter.closest("li"), label: submitter.closest("details") ? "Edit" : submitter.textContent }
  }

  keepFocus({ detail }) {
    const { render } = detail
    detail.render = async (stream) => {
      await render(stream)
      if (!this.sent || this.sent.submitter.isConnected) return

      const { comment, label } = this.sent
      this.sent = null
      if (this.open) this.focusOn(comment, label)
    }
  }

  focusOn(comment, label) {
    if (!comment) return this.bodyTarget.focus()

    const same = [ ...comment.querySelectorAll("button, summary") ].find((button) => button.textContent.trim() === label)
    // A deleted comment only has the note.
    if (!same) comment.tabIndex = -1
    ;(same || comment).focus()
  }

  // A click anywhere but the box or the open passage closes it.
  closeIfOutside(event) {
    if (!this.open || this.boxTarget.contains(event.target)) return
    if (this.pointerOnOpenPassage(event)) return
    this.returnTo = null
    this.close()
  }

  // The reverse of calculateOffset: counts through the chapter's text to find the two positions.
  rangeFor(start, end) {
    const walker = document.createTreeWalker(this.textTarget, NodeFilter.SHOW_TEXT)
    const range = document.createRange()
    let counted = 0
    let started = false

    for (let node = walker.nextNode(); node; node = walker.nextNode()) {
      if (!started && start <= counted + node.length) {
        range.setStart(node, start - counted)
        started = true
      }
      if (started && end <= counted + node.length) {
        range.setEnd(node, end - counted)
        return range
      }
      counted += node.length
    }

    return null
  }
}
