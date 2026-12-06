import AppKit
import Observation
import UniformTypeIdentifiers

@MainActor
@Observable
final class AppState {
    private(set) var sessions: [TerminalSession] = []
    var activeSessionID: TerminalSession.ID? {
        didSet {
            updateDirectoryPolling()
            quickOpen = nil
            contentSearch = nil
        }
    }

    var activeSession: TerminalSession? {
        sessions.first { $0.id == activeSessionID }
    }

    /// Whether the active terminal shows its file browser.
    var isFileBrowserVisible: Bool {
        activeSession?.isFileBrowserVisible == true
    }
    /// Working directory of the active terminal, shown in the file browser.
    private(set) var fileBrowserRoot: URL?
    /// Working directory of the active terminal's focused pane, kept current even
    /// while the file browser is hidden.
    private(set) var activeDirectory: URL?

    /// The window title: where the active terminal is, as `~/…` under the home folder.
    var windowTitle: String {
        activeDirectory.map { ($0.path as NSString).abbreviatingWithTildeInPath } ?? "Termos"
    }
    /// Bumped whenever the terminal or editor should take keyboard focus back.
    private(set) var mainFocusRequest = 0
    /// The Cmd+P file finder, while it is open.
    private(set) var quickOpen: QuickOpenModel?
    /// The Cmd+E content search, while it is open.
    private(set) var contentSearch: ContentSearchModel?

    @ObservationIgnored let fileBrowserMemory = FileBrowserMemory()
    @ObservationIgnored private var directoryPollTimer: Timer?

    init() {
        newSession()

        // Files edited from the terminal (or elsewhere) while Termos was in the background.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkActiveDocumentOnDisk() }
        }
    }

    // MARK: File browser

    func toggleFileBrowser() {
        if activeSession?.review != nil {
            hideReview()
            showFileBrowser()
        } else if isFileBrowserVisible {
            hideFileBrowser()
        } else {
            showFileBrowser()
        }
    }

    func showFileBrowser() {
        guard let session = activeSession, !session.isFileBrowserVisible else { return }
        session.isFileBrowserVisible = true
        updateDirectoryPolling()
    }

    func hideFileBrowser() {
        guard let session = activeSession, session.isFileBrowserVisible else { return }
        session.isFileBrowserVisible = false
        updateDirectoryPolling()
        requestMainFocus()
    }

    /// Follows `cd` in the active terminal, for the window title. There is no event for
    /// it, so the shell's directory is read twice a second.
    private func updateDirectoryPolling() {
        refreshDirectories()
        guard directoryPollTimer == nil else { return }
        directoryPollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshDirectories() }
        }
    }

    /// The file browser follows the directory only while it is visible.
    private func refreshDirectories() {
        let directory = activeSession?.currentDirectory()
        if directory?.path != activeDirectory?.path {
            activeDirectory = directory
        }
        guard isFileBrowserVisible, let directory, directory.path != fileBrowserRoot?.path else { return }
        fileBrowserRoot = directory
    }

    // MARK: Review

    /// Cmd+R: the git changes of the active terminal's repository, to stage or discard.
    func toggleReview() {
        if activeSession?.review != nil {
            hideReview()
        } else {
            showReview()
        }
    }

    func showReview() {
        guard let session = activeSession, session.review == nil,
              let directory = session.currentDirectory() else { return }
        quickOpen = nil
        contentSearch = nil
        session.review = ReviewModel(directory: directory, initialSelection: session.lastReviewSelection)
    }

    func hideReview() {
        guard let session = activeSession, let review = session.review else { return }
        session.lastReviewSelection = review.selectionID
        session.review = nil
        mainFocusRequest += 1
    }

    // MARK: Quick open

    /// Cmd+P: searches the active terminal's working directory, from the terminal or
    /// the editor. The chosen file opens in the editor.
    func toggleQuickOpen() {
        if quickOpen != nil {
            dismissQuickOpen()
        } else if let root = activeSession?.currentDirectory() {
            contentSearch = nil
            quickOpen = QuickOpenModel(root: root)
        }
    }

    func dismissQuickOpen() {
        quickOpen = nil
        mainFocusRequest += 1
    }

    func openFromQuickOpen(_ url: URL) {
        quickOpen = nil
        openFile(url)
        mainFocusRequest += 1
    }

    // MARK: Terminal find

    /// Cmd+F / Cmd+G / Shift+Cmd+G: SwiftTerm's own find bar in the focused pane.
    /// The editor catches Cmd+F itself before the menu sees it, so this only runs
    /// for the terminal.
    func performTerminalFind(_ action: NSTextFinder.Action) {
        guard let session = activeSession, session.review == nil, !session.editor.isVisible else { return }
        let item = NSMenuItem()
        item.tag = action.rawValue
        session.focusedPane.performTextFinderAction(item)
    }

    // MARK: Content search

    /// Cmd+E: searches the contents of the files under the active terminal's working
    /// directory. Starts with the text selected in the editor, if any.
    func toggleContentSearch() {
        if contentSearch != nil {
            dismissContentSearch()
        } else if let root = activeSession?.currentDirectory() {
            quickOpen = nil
            contentSearch = ContentSearchModel(root: root, query: selectedEditorText())
        }
    }

    func dismissContentSearch() {
        contentSearch = nil
        mainFocusRequest += 1
    }

    /// Opens the file of a found line and selects the match in it.
    func openFromContentSearch(_ match: ContentMatch, in model: ContentSearchModel) {
        contentSearch = nil
        openFile(model.url(of: match))
        if let document = activeDocument, document.url == model.url(of: match).standardizedFileURL {
            document.reveal(line: match.line, column: match.column, length: match.length)
        }
        mainFocusRequest += 1
    }

    /// The editor's selection when it is a single, non-empty line.
    private func selectedEditorText() -> String? {
        guard let textView = activeDocument?.controller.textView,
              let range = textView.selectionManager.textSelections.first?.range,
              range.length > 0, range.length <= 200 else { return nil }
        let text = (textView.string as NSString).substring(with: range)
        return text.contains(where: \.isNewline) ? nil : text
    }

    // MARK: Editor

    var isEditorVisible: Bool {
        activeSession?.editor.isVisible == true
    }

    var activeDocument: EditorDocument? {
        guard let session = activeSession, session.review == nil, session.editor.isVisible else { return nil }
        let editor = session.editor
        return editor.activeDocument
    }

    /// Cmd+O, from the terminal or the editor: picks files to open in the editor,
    /// starting in the active terminal's working directory.
    func showOpenPanel() {
        guard activeSession != nil else { return }
        quickOpen = nil
        contentSearch = nil
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.directoryURL = activeSession?.currentDirectory()
        guard panel.runModal() == .OK else { return }
        for url in panel.urls { openFile(url) }
        mainFocusRequest += 1
    }

    /// Imports terminal sessions and their commands from a YAML layout file.
    func importTerminalLayout() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = ["yaml", "yml"].compactMap { extensionName in
            UTType(filenameExtension: extensionName)
        }
        panel.directoryURL = activeSession?.currentDirectory()
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let layouts = try TerminalLayout.load(from: url)
            let baseDirectory = activeSession?.currentDirectory()
            for layout in layouts {
                let directory = try layout.directory(relativeTo: baseDirectory)
                let session = makeSession(directory: directory, commands: layout.commands)
                session.customTitle = layout.name
                sessions.append(session)
                activeSessionID = session.id
            }
            mainFocusRequest += 1
        } catch {
            Alerts.show(error)
        }
    }

    func openFile(_ url: URL) {
        guard let editor = activeSession?.editor else { return }
        hideReview()
        do {
            try editor.open(url)
            checkActiveDocumentOnDisk()
        } catch {
            Alerts.show(error)
        }
    }

    /// Cmd+click on a path in the terminal: opens the file in the editor, at the line and
    /// column when the link names them. Directories and files the editor refuses (binary,
    /// too large) open in their default app instead.
    func open(_ link: TerminalFileLink, in session: TerminalSession) {
        guard session.id == activeSessionID else { return }
        if link.isDirectory {
            NSWorkspace.shared.open(link.url)
            return
        }
        hideReview()
        do {
            try session.editor.open(link.url)
        } catch is EditorDocumentError {
            NSWorkspace.shared.open(link.url)
            return
        } catch {
            Alerts.show(error)
            return
        }
        checkActiveDocumentOnDisk()
        if let line = link.line, let document = activeDocument, document.url == link.url {
            document.reveal(line: line, column: link.column ?? 1, length: 0)
        }
        mainFocusRequest += 1
    }

    /// Cmd+N: a new, empty file in the editor. Where it goes is asked on the first save.
    func newDocument() {
        guard let editor = activeSession?.editor else { return }
        hideReview()
        editor.newDocument()
        mainFocusRequest += 1
    }

    func selectDocument(_ document: EditorDocument) {
        activeSession?.editor.activeDocumentID = document.id
        checkActiveDocumentOnDisk()
    }

    func showTerminal() {
        guard let editor = activeSession?.editor, editor.isVisible else { return }
        editor.isVisible = false
        mainFocusRequest += 1
    }

    /// Switches between the terminal and the editor of the active session.
    func toggleEditor() {
        guard let editor = activeSession?.editor else { return }
        if activeSession?.review != nil {
            hideReview()
        } else if editor.isVisible {
            showTerminal()
        } else if editor.activeDocument != nil {
            editor.isVisible = true
            checkActiveDocumentOnDisk()
        }
    }

    /// Cmd+M: switches a Markdown file between its editor and the rendered preview.
    func toggleMarkdownPreview() {
        guard let document = activeDocument, document.isMarkdown else { return }
        document.isPreviewingMarkdown.toggle()
        mainFocusRequest += 1
    }

    func saveActiveDocument() {
        guard let document = activeDocument else { return }
        save(document)
    }

    func closeDocument(_ document: EditorDocument) {
        guard let editor = activeSession?.editor else { return }
        if document.isDirty {
            switch Alerts.askToSave([document]) {
            case .save: guard save(document) else { return }
            case .discard: break
            case .cancel: return
            }
        }
        editor.close(document)
        if !editor.isVisible { mainFocusRequest += 1 }
    }

    /// Cmd+W: closes review mode or the open file when shown, otherwise the focused
    /// pane of a split terminal, otherwise the terminal.
    func closeActiveItem() {
        if activeSession?.review != nil {
            hideReview()
        } else if let document = activeDocument {
            closeDocument(document)
        } else if let session = activeSession, session.isSplit {
            session.closeFocusedPane()
            refreshDirectories()
            mainFocusRequest += 1
        } else {
            closeActiveSession()
        }
    }

    @discardableResult
    private func save(_ document: EditorDocument) -> Bool {
        do {
            if document.url == nil {
                guard let url = askWhereToSave(document) else { return false }
                try document.save(to: url)
            } else {
                try document.save()
            }
            return true
        } catch {
            Alerts.show(error)
            return false
        }
    }

    /// Save panel for a new file, starting in the active terminal's working directory.
    private func askWhereToSave(_ document: EditorDocument) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = document.name
        panel.directoryURL = activeSession?.currentDirectory()
        panel.canCreateDirectories = true
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// Asks before discarding unsaved files. Returns false when the user cancels.
    private func resolveUnsavedDocuments(in session: TerminalSession) -> Bool {
        let dirty = session.editor.documents.filter(\.isDirty)
        guard !dirty.isEmpty else { return true }
        switch Alerts.askToSave(dirty) {
        case .save: return dirty.allSatisfy { save($0) }
        case .discard: return true
        case .cancel: return false
        }
    }

    /// Asks about unsaved files in every terminal, e.g. before quitting.
    func resolveAllUnsavedDocuments() -> Bool {
        sessions.allSatisfy { resolveUnsavedDocuments(in: $0) }
    }

    /// Reloads the visible file if it changed on disk, asking first when it has unsaved edits.
    private func checkActiveDocumentOnDisk() {
        guard let document = activeDocument, document.changedOnDisk else { return }
        if document.isDirty {
            let choice = Alerts.ask(
                "“\(document.name)” changed on disk.",
                info: "Do you want to reload it and lose your unsaved changes?",
                buttons: ["Keep My Version", "Reload"]
            )
            guard choice == 1 else {
                document.ignoreDiskChange()
                return
            }
        }
        do {
            try document.reload()
        } catch {
            Alerts.show(error)
        }
    }

    /// Hands keyboard focus back to whatever fills the main area.
    func requestMainFocus() {
        mainFocusRequest += 1
    }

    // MARK: Sessions

    /// Opens a new terminal in the working directory of the active one.
    func newSession() {
        let session = makeSession(directory: activeSession?.currentDirectory())
        sessions.append(session)
        activeSessionID = session.id
    }

    private func makeSession(directory: URL?, commands: [String] = []) -> TerminalSession {
        let session = TerminalSession(startDirectory: directory, commands: commands)
        session.onExit = { [weak self] session in
            // The shell is already gone; unsaved files can still be saved.
            _ = self?.resolveUnsavedDocuments(in: session)
            self?.remove(session)
        }
        session.onOpenFile = { [weak self] session, link in self?.open(link, in: session) }
        return session
    }

    /// Names a terminal in the list. An empty name goes back to the title set by the shell.
    func rename(_ session: TerminalSession, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        session.customTitle = trimmed.isEmpty ? nil : trimmed
    }

    /// Cmd+H: adds a pane to the shown terminal, up to four panes.
    func splitTerminal() {
        guard let session = activeSession, session.review == nil, !session.editor.isVisible else { return }
        guard session.canSplit else { return }
        session.split()
        mainFocusRequest += 1
    }

    /// Terminal menu: moves keyboard focus to a pane of a split terminal.
    func focusPane(_ index: Int) {
        guard let session = activeSession, session.isSplit, session.review == nil,
              !session.editor.isVisible, session.panes.indices.contains(index) else { return }
        session.focusedPaneIndex = index
        refreshDirectories()
        mainFocusRequest += 1
    }

    func closeActiveSession() {
        guard let session = activeSession else { return }
        close(session)
    }

    /// Asks first, since the shell and everything running in it ends with the terminal.
    func close(_ session: TerminalSession) {
        guard Alerts.confirmClose(session), resolveUnsavedDocuments(in: session) else { return }
        session.terminate()
        remove(session)
    }

    /// Cmd+[ selects the previous terminal, wrapping from the first to the last.
    func selectPreviousSession() {
        selectSession(offset: -1)
    }

    /// Cmd+] selects the next terminal, wrapping from the last to the first.
    func selectNextSession() {
        selectSession(offset: 1)
    }

    private func selectSession(offset: Int) {
        guard sessions.count > 1,
              let activeSessionID,
              let index = sessions.firstIndex(where: { $0.id == activeSessionID }) else { return }
        let nextIndex = (index + offset + sessions.count) % sessions.count
        self.activeSessionID = sessions[nextIndex].id
    }

    /// Reorders terminals dragged in the list; their shortcuts follow the new positions.
    func moveSessions(fromOffsets source: IndexSet, toOffset destination: Int) {
        sessions.move(fromOffsets: source, toOffset: destination)
    }

    private func remove(_ session: TerminalSession) {
        guard let index = sessions.firstIndex(where: { $0.id == session.id }) else { return }
        sessions.remove(at: index)

        if sessions.isEmpty {
            NSApp.terminate(nil)
        } else if activeSessionID == session.id {
            activeSessionID = sessions[min(index, sessions.count - 1)].id
        }
    }
}
