import AppKit
import Observation
import UniformTypeIdentifiers

enum EditorDocumentError: LocalizedError {
    case tooLarge(URL)
    case binary(URL)
    case unreadable(URL)

    var errorDescription: String? {
        switch self {
        case .tooLarge(let url): "“\(url.lastPathComponent)” is larger than 10 MB."
        case .binary(let url): "“\(url.lastPathComponent)” looks like a binary file."
        case .unreadable(let url): "“\(url.lastPathComponent)” could not be read as text."
        }
    }
}

/// A file open in the editor, with its own editor view controller, so undo
/// history and cursor positions survive switching between files.
///
/// A new file (Cmd+N) has no URL until it is first saved.
@MainActor
@Observable
final class EditorDocument: Identifiable {
    static let maximumSize = 10 * 1024 * 1024

    let id = UUID()
    private(set) var url: URL?
    private(set) var isDirty = false
    /// Shows the rendered Markdown instead of the editor (Cmd+M).
    var isPreviewingMarkdown = false
    /// Bumped when the text is replaced from disk, so the Markdown preview re-renders.
    private(set) var textRevision = 0
    /// Shown in place of the file name while the document has no URL.
    @ObservationIgnored private let untitledName: String

    @ObservationIgnored let controller: EditorViewController
    @ObservationIgnored private var encoding: String.Encoding
    @ObservationIgnored private var diskModificationDate: Date?
    /// Text to select and scroll to once the editor is laid out in the window.
    @ObservationIgnored private var pendingReveal: EditorCursorPosition?

    var name: String { url?.lastPathComponent ?? untitledName }

    var isMarkdown: Bool {
        guard let url else { return false }
        return ["md", "markdown", "mdown", "mkd"].contains(url.pathExtension.lowercased())
    }

    var icon: NSImage {
        url.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSWorkspace.shared.icon(for: .plainText)
    }

    convenience init(url: URL) throws {
        let (text, encoding) = try Self.read(url)
        self.init(url: url, untitledName: url.lastPathComponent, text: text, encoding: encoding)
    }

    /// An empty document that is not on disk yet.
    convenience init(untitledName: String) {
        self.init(url: nil, untitledName: untitledName, text: "", encoding: .utf8)
    }

    private init(url: URL?, untitledName: String, text: String, encoding: String.Encoding) {
        self.url = url
        self.untitledName = untitledName
        self.encoding = encoding
        diskModificationDate = url.flatMap(Self.modificationDate(of:))

        controller = EditorViewController(
            string: text,
            language: url.map { Self.language(for: $0, text: text) } ?? .plain,
            appearance: NSApp.effectiveAppearance
        )
        controller.onTextChange = { [weak self] in self?.isDirty = true }
    }

    /// Writes the file. `destination` gives an untitled document its location;
    /// the language is then detected from the new file name.
    func save(to destination: URL? = nil) throws {
        guard let target = destination ?? url else { return }
        trimTrailingWhitespace()
        let text = controller.text
        guard let data = text.data(using: encoding) ?? text.data(using: .utf8) else {
            throw EditorDocumentError.unreadable(target)
        }
        try data.write(to: target, options: .atomic)
        if target != url {
            url = target
            controller.setLanguage(Self.language(for: target, text: text))
        }
        diskModificationDate = Self.modificationDate(of: target)
        isDirty = false
    }

    /// Detects the language from the file name, with common template and scripting
    /// extensions handled explicitly.
    private static func language(for url: URL, text: String) -> EditorLanguage {
        if isERB(url) {
            return .html
        }
        return EditorLanguage.detect(url: url, text: text)
    }

    private static func isERB(_ url: URL) -> Bool {
        url.pathExtension.lowercased() == "erb"
    }

    /// Whether the file on disk changed since it was opened, saved or reloaded here.
    var changedOnDisk: Bool {
        guard let url, let current = Self.modificationDate(of: url) else { return false }
        return current != diskModificationDate
    }

    func reload() throws {
        guard let url else { return }
        let (text, encoding) = try Self.read(url)
        self.encoding = encoding
        diskModificationDate = Self.modificationDate(of: url)
        controller.setText(text)
        isDirty = false
        textRevision += 1
    }

    private static let trailingWhitespace = try! NSRegularExpression(pattern: "[ \\t]+$", options: .anchorsMatchLines)

    /// Removes spaces and tabs at line ends in the editor itself, as one undo step.
    private func trimTrailingWhitespace() {
        let textView = controller.textView
        let text = textView.string
        let ranges = Self.trailingWhitespace
            .matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
            .map(\.range)
        guard !ranges.isEmpty else { return }

        textView.undoManager?.beginUndoGrouping()
        for range in ranges.sorted(by: { $0.location > $1.location }) {
            textView.replaceCharacters(in: range, with: "")
        }
        textView.undoManager?.endUndoGrouping()
    }

    /// Selects `length` characters at a 1-based line and UTF-16 column and scrolls them
    /// into the middle of the editor, now if it is on screen or else once it is shown.
    func reveal(line: Int, column: Int, length: Int) {
        pendingReveal = EditorCursorPosition(
            start: (line: line, column: column),
            end: (line: line, column: column + length)
        )
        if controller.textView.window != nil { applyPendingReveal() }
    }

    /// Called by the editor host after it has laid the editor out.
    func applyPendingReveal() {
        guard let position = pendingReveal else { return }
        let textView = controller.textView
        pendingReveal = nil
        textView.layoutSubtreeIfNeeded()
        controller.setCursorPositions([position])
        controller.scrollToSelection()
    }

    /// Records the current disk state as seen, so the user is not asked again.
    func ignoreDiskChange() {
        guard let url else { return }
        diskModificationDate = Self.modificationDate(of: url)
    }

    private static func read(_ url: URL) throws -> (String, String.Encoding) {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size <= maximumSize else { throw EditorDocumentError.tooLarge(url) }
        guard let data = try? Data(contentsOf: url) else { throw EditorDocumentError.unreadable(url) }
        guard !data.prefix(8000).contains(0) else { throw EditorDocumentError.binary(url) }

        if let text = String(data: data, encoding: .utf8) {
            return (text, .utf8)
        }
        var converted: NSString?
        let detected = NSString.stringEncoding(for: data, encodingOptions: nil, convertedString: &converted, usedLossyConversion: nil)
        guard detected != 0, let converted else { throw EditorDocumentError.unreadable(url) }
        return (converted as String, String.Encoding(rawValue: detected))
    }

    private static func modificationDate(of url: URL) -> Date? {
        // Uncached read: URL resource values may be served from a stale cache.
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }
}
