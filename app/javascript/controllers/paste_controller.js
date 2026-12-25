import { Controller } from "@hotwired/stimulus"

// A box to paste a manuscript into. It keeps the formatting the app can show, and nothing else, so what's in the box is what
// readers will see. The server cleans it again.
export default class extends Controller {
  static targets = [ "box", "manuscript" ]

  static BLOCKS = [ "P", "H1", "H2", "H3", "H4", "H5", "H6", "BLOCKQUOTE", "PRE", "UL", "OL", "LI",
                    "TABLE", "THEAD", "TBODY", "TFOOT", "TR", "TH", "TD" ]
  static MARKS = { B: "strong", STRONG: "strong", I: "em", EM: "em", U: "u", INS: "u", S: "s", STRIKE: "s", DEL: "s", SUB: "sub", SUP: "sup" }
  // What someone doesn't see when they copy it.
  static HIDDEN = [ "STYLE", "SCRIPT", "TITLE", "TEMPLATE" ]

  paste(event) {
    const html = event.clipboardData.getData("text/html")
    const text = event.clipboardData.getData("text/plain")
    if (!html && !text) return

    event.preventDefault()
    // Unlike changing the box ourselves, this can be undone.
    document.execCommand("insertHTML", false, html ? this.clean(html) : this.paragraphs(text))
  }

  // Cleaned again, because typing and dragging text in don't go through paste.
  submit() {
    this.manuscriptTarget.value = this.clean(this.boxTarget.innerHTML)
  }

  paragraphs(text) {
    const lines = text.split(/\r\n|\r|\n/).map((line) => {
      const paragraph = document.createElement("p")
      paragraph.append(line.trim() ? line : document.createElement("br"))
      return paragraph.outerHTML
    })
    return lines.join("")
  }

  clean(html) {
    const source = new DOMParser().parseFromString(html, "text/html")
    this.styles = this.stylesIn(source)
    this.result = document.createElement("div")
    this.line = null
    source.body.childNodes.forEach((node) => this.copy(node, this.result, { marks: [] }))
    return this.result.innerHTML
  }

  // Each element's CSS. Apple's apps put theirs in a style tag, and Google Docs puts it on the elements.
  stylesIn(source) {
    const styles = new Map()
    const add = (element, css) => styles.set(element, `${styles.get(element) || ""};${css}`)

    source.querySelectorAll("style").forEach(({ textContent }) => {
      const sheet = new CSSStyleSheet()
      sheet.replaceSync(textContent.replace(/<!--|-->/g, ""))
      for (const { selectorText, style } of sheet.cssRules) {
        if (selectorText) source.querySelectorAll(selectorText).forEach((element) => add(element, style.cssText))
      }
    })
    source.querySelectorAll("[style]").forEach((element) => add(element, element.getAttribute("style")))
    return styles
  }

  // Marks, such as italics, and the alignment are passed down, and only written around text and on blocks.
  copy(node, parent, { marks, align }) {
    if (node.nodeType === Node.TEXT_NODE) return this.copyText(node.data, parent, marks)
    if (node.nodeType !== Node.ELEMENT_NODE || this.constructor.HIDDEN.includes(node.tagName)) return
    if (node.tagName === "BR") return this.copyBreak(parent)

    const { style } = Object.assign(document.createElement("i"), { style: this.styles.get(node) || "" })
    const formatting = { marks: this.marksFor(node, style, marks), align: this.alignmentOf(node, style) || align }
    const block = this.blockFor(node)
    if (block) {
      this.line = null
      parent = parent.appendChild(document.createElement(block))
      if ([ "center", "right" ].includes(formatting.align)) parent.className = `text-${formatting.align}`
    }

    node.childNodes.forEach((child) => this.copy(child, parent, formatting))
    if (block === "P" && !parent.textContent.trim()) parent.replaceChildren(document.createElement("br"))
    if (block) this.line = null
  }

  copyText(text, parent, marks) {
    if (!text.trim() && (parent.matches("ul, ol, table, thead, tbody, tfoot, tr") || (parent === this.result && !this.line))) return
    if (parent === this.result) parent = this.line ||= parent.appendChild(document.createElement("p"))

    marks.forEach((mark) => {
      parent = parent.appendChild(document.createElement(mark === "smallcaps" ? "span" : mark))
      if (mark === "smallcaps") parent.className = mark
    })
    parent.append(text)
  }

  // Outside a paragraph, it ends the line, or is a blank one.
  copyBreak(parent) {
    if (parent === this.result && this.line) return this.line = null
    if (parent === this.result) parent = parent.appendChild(document.createElement("p"))
    parent.append(document.createElement("br"))
  }

  // Some apps use a div for each paragraph, and some put one around everything.
  blockFor(node) {
    if (this.constructor.BLOCKS.includes(node.tagName) || node.tagName === "HR") return node.tagName
    if (node.tagName === "DIV" && !node.querySelector([ ...this.constructor.BLOCKS, "HR", "DIV" ].join())) return "P"
  }

  marksFor(node, style, marks) {
    marks = new Set(marks)
    const lines = `${style.textDecoration} ${style.textDecorationLine}`
    const mark = this.constructor.MARKS[node.tagName]

    if (mark) marks.add(mark)
    // Google Docs puts everything in a <b> that isn't bold.
    if (style.fontWeight) marks[style.fontWeight === "bold" || style.fontWeight >= 600 ? "add" : "delete"]("strong")
    if (style.fontStyle) marks[style.fontStyle === "normal" ? "delete" : "add"]("em")
    // Links aren't kept, so their underlines aren't either.
    if (lines.includes("underline") && !node.closest("a")) marks.add("u")
    if (lines.includes("line-through")) marks.add("s")
    if (style.verticalAlign === "super") marks.add("sup")
    if (style.verticalAlign === "sub") marks.add("sub")
    if (style.fontVariantCaps === "small-caps" || node.classList.contains("smallcaps")) marks.add("smallcaps")
    return [ ...marks ]
  }

  alignmentOf(node, style) {
    if (node.tagName === "CENTER" || node.classList.contains("text-center")) return "center"
    if (node.classList.contains("text-right")) return "right"
    return style.textAlign || node.getAttribute("align")
  }
}
