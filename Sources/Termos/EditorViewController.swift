import AppKit

struct EditorCursorPosition {
    let start: (line: Int, column: Int)
    let end: (line: Int, column: Int)
}

@MainActor
final class EditorViewController: NSViewController, NSTextViewDelegate {
    let textView: EditorTextView
    private let scrollView: NSScrollView
    private let gutter: EditorLineNumberView
    private var highlighter: EditorSyntaxHighlighter
    private(set) var language: EditorLanguage
    var onTextChange: (() -> Void)?

    var text: String { textView.string }

    init(string: String, language: EditorLanguage, appearance: NSAppearance) {
        self.language = language
        highlighter = EditorSyntaxHighlighter(language: language, theme: EditorAppearance.theme(for: appearance))
        textView = EditorTextView(frame: .zero)
        scrollView = NSScrollView(frame: .zero)
        gutter = EditorLineNumberView()
        super.init(nibName: nil, bundle: nil)

        textView.delegate = self
        textView.isRichText = false
        textView.allowsUndo = true
        textView.usesFindPanel = true
        textView.font = EditorAppearance.font
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.defaultTabInterval = ("  " as NSString).size(withAttributes: [.font: EditorAppearance.font]).width
        paragraphStyle.tabStops = []
        textView.defaultParagraphStyle = paragraphStyle
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.isHorizontallyResizable = true
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.string = string
        textView.onTextChange = { [weak self] in self?.onTextChange?() }

        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.documentView = textView
        scrollView.verticalRulerView = gutter
        scrollView.hasVerticalRuler = true
        scrollView.rulersVisible = true
        gutter.clientView = textView
        applyTheme(EditorAppearance.theme(for: appearance))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func loadView() {
        view = scrollView
    }

    func setText(_ text: String) {
        textView.string = text
        textView.setEditorSelections([NSRange(location: 0, length: 0)])
        rehighlight()
    }

    func setLanguage(_ language: EditorLanguage) {
        self.language = language
        highlighter = EditorSyntaxHighlighter(language: language, theme: EditorAppearance.theme(for: view.effectiveAppearance))
        rehighlight()
    }

    func applyTheme(_ theme: EditorAppearance.Theme) {
        textView.backgroundColor = theme.background
        textView.textColor = theme.text
        textView.insertionPointColor = theme.insertionPoint
        textView.selectedTextAttributes = [
            .backgroundColor: theme.selection,
            .foregroundColor: theme.text
        ]
        gutter.theme = theme
        rehighlight()
    }

    func setCursorPositions(_ positions: [EditorCursorPosition]) {
        let ranges = positions.map { position -> NSRange in
            let start = offset(for: position.start)
            let end = offset(for: position.end)
            return NSRange(location: start, length: max(0, end - start))
        }
        textView.setEditorSelections(ranges)
    }

    func scrollToSelection() {
        textView.scrollRangeToVisible(textView.selectedRange())
    }

    func textViewDidChange(_ notification: Notification) {
        rehighlight()
        gutter.needsDisplay = true
        onTextChange?()
    }

    private func rehighlight() {
        guard let storage = textView.textStorage else { return }
        let selections = textView.selectedRanges
        highlighter.apply(to: storage)
        textView.selectedRanges = selections
    }

    private func offset(for position: (line: Int, column: Int)) -> Int {
        let source = textView.string as NSString
        var currentLine = 1
        var lineStart = 0
        while currentLine < position.line, lineStart < source.length {
            let line = source.lineRange(for: NSRange(location: lineStart, length: 0))
            lineStart = NSMaxRange(line)
            currentLine += 1
        }
        return min(lineStart + max(0, position.column - 1), source.length)
    }
}

final class EditorLineNumberView: NSRulerView {
    var theme = EditorAppearance.light

    override var isFlipped: Bool { true }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let textView = clientView as? NSTextView else { return }
        let layout = textView.layoutManager!
        let visible = textView.visibleRect
        let glyphRange = layout.glyphRange(forBoundingRect: visible, in: textView.textContainer!)
        let characters = layout.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
        let string = textView.string as NSString
        var line = string.substring(to: characters.location).components(separatedBy: "\n").count
        var location = characters.location

        while location <= NSMaxRange(characters) {
            let lineRange = string.lineRange(for: NSRange(location: location, length: 0))
            let glyph = layout.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)
            let rect = layout.boundingRect(forGlyphRange: glyph, in: textView.textContainer!)
            let number = "\(line)" as NSString
            number.draw(at: NSPoint(x: bounds.width - 8 - number.size().width, y: rect.minY + textView.textContainerInset.height), withAttributes: [
                .font: EditorAppearance.font,
                .foregroundColor: theme.comments
            ])
            let next = NSMaxRange(lineRange)
            if next <= location { break }
            location = next
            line += 1
        }
    }
}
