import AppKit

final class EditorTextView: NSTextView {
    static let indentation = String(repeating: " ", count: 2)

    private(set) var editorSelections: [NSRange] = []
    var onTextChange: (() -> Void)?

    override var selectedRanges: [NSValue] {
        didSet {
            editorSelections = selectedRanges.map(\.rangeValue)
            if editorSelections.isEmpty { editorSelections = [selectedRange] }
        }
    }

    override func insertText(_ insertString: Any, replacementRange: NSRange) {
        guard editorSelections.count > 1, let string = insertString as? String else {
            super.insertText(insertString, replacementRange: replacementRange)
            return
        }
        replaceSelections(with: string)
    }

    override func deleteBackward(_ sender: Any?) {
        guard editorSelections.count > 1 else {
            super.deleteBackward(sender)
            return
        }
        let ranges = editorSelections.map { range in
            range.length > 0 ? range : NSRange(location: max(0, range.location - 1), length: range.location == 0 ? 0 : 1)
        }
        replaceSelections(with: "", ranges: ranges)
    }

    override func keyDown(with event: NSEvent) {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if modifiers == [.command, .option], event.keyCode == 125 || event.keyCode == 126 {
            addCursorOnAdjacentLine(direction: event.keyCode == 125 ? 1 : -1)
            return
        }
        if modifiers == [.command], event.keyCode == 2 {
            selectNextOccurrence()
            return
        }
        super.keyDown(with: event)
    }

    override func insertTab(_ sender: Any?) {
        insertText(Self.indentation, replacementRange: selectedRange)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if modifiers == [.command], event.keyCode == 2 {
            selectNextOccurrence()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    func setEditorSelections(_ ranges: [NSRange]) {
        let valid = ranges.filter { $0.location >= 0 && NSMaxRange($0) <= string.utf16.count }
        editorSelections = valid.isEmpty ? [NSRange(location: 0, length: 0)] : valid
        selectedRanges = editorSelections.map(NSValue.init(range:))
    }

    private func replaceSelections(with replacement: String, ranges: [NSRange]? = nil) {
        let ranges = (ranges ?? editorSelections).sorted { $0.location > $1.location }
        let textStorage = self.textStorage!
        textStorage.beginEditing()
        var newSelections: [NSRange] = []
        for range in ranges {
            textStorage.replaceCharacters(in: range, with: replacement)
            newSelections.append(NSRange(location: range.location, length: replacement.utf16.count))
        }
        textStorage.endEditing()
        setEditorSelections(newSelections.reversed().map { NSRange(location: $0.location + $0.length, length: 0) })
        didChangeText()
        onTextChange?()
    }

    private func addCursorOnAdjacentLine(direction: Int) {
        let current = editorSelections.last ?? selectedRange
        let location = current.location
        let line = (string as NSString).lineRange(for: NSRange(location: location, length: 0))
        let target = direction > 0 ? NSMaxRange(line) : max(0, line.location - 1)
        guard target >= 0, target <= string.utf16.count else { return }
        let targetLine = (string as NSString).lineRange(for: NSRange(location: target, length: 0))
        let column = location - line.location
        let targetLocation = min(targetLine.location + column, targetLine.location + targetLine.length - (targetLine.length > 0 ? 1 : 0))
        setEditorSelections(editorSelections + [NSRange(location: targetLocation, length: 0)])
    }

    private func selectNextOccurrence() {
        let selections = selectedRanges.map(\.rangeValue)
        guard let primary = selections.last, primary.length > 0 else { return }
        let needle = (string as NSString).substring(with: primary)
        let searchStart = NSMaxRange(primary)
        let full = NSRange(location: searchStart, length: string.utf16.count - searchStart)
        let next = (string as NSString).range(of: needle, options: [], range: full)
        guard next.location != NSNotFound else { return }
        setEditorSelections(selections + [next])
    }
}
