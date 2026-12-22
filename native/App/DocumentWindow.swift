import AppKit
import UniformTypeIdentifiers

@available(macOS 26.0, *)
@MainActor
final class DocumentWindow: NSWindowController, NSWindowDelegate, NSToolbarDelegate, NSSplitViewDelegate {
    let engine: CalculationEngine
    let modern = ModernWorkspace()
    let classic = ClassicEditorView()
    let catalog = CatalogView()
    private let split = NSSplitView()
    private let editorHost = NSView()
    private let status = label("", size: 13)
    private var classicStack: NSStackView!
    private var toolbarItems: [NSToolbarItem.Identifier: NSToolbarItem] = [:]
    private var reply = EngineReply(data: [:])
    private(set) var transcript = ""
    private(set) var draft = ""
    private(set) var url: URL?
    private(set) var busy = false
    private(set) var modified = false
    private var initialized = false
    private var classicDraftPrefix: String?
    private var appearanceObservation: NSKeyValueObservation?
    private let historyUndo = UndoManager()
    var onClose: (() -> Void)?
    var isClassic: Bool { Preferences.shared.settings.appearance == "classic" }
    var reservedSymbols: Set<String> {
        Set(["variables", "units", "constants", "functions"].flatMap { key in
            reply.catalog(key).compactMap { $0["symbol"] as? String ?? $0["name"] as? String }
        })
    }
    var currentDocument: String {
        guard !draft.isEmpty else { return transcript }
        return transcript + (transcript.isEmpty || transcript.hasSuffix("\n") ? "" : "\n") + draft
    }

    init(createDocument: Bool) throws {
        engine = try CalculationEngine()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1060, height: 780),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.minSize = NSSize(width: 640, height: 520)
        window.isRestorable = false
        window.tabbingMode = .preferred
        window.tabbingIdentifier = "PhyxCalcDocument"
        super.init(window: window)
        window.delegate = self; window.center(); window.isReleasedWhenClosed = false
        split.isVertical = true; split.dividerStyle = .thin; split.delegate = self
        split.addArrangedSubview(editorHost); split.addArrangedSubview(catalog)
        split.setHoldingPriority(.defaultLow, forSubviewAt: 0)
        split.setHoldingPriority(.defaultHigh, forSubviewAt: 1)
        window.contentView = split
        classicStack = NSStackView(views: [classic, status])
        classicStack.orientation = .vertical; classicStack.alignment = .leading; classicStack.spacing = 0
        classic.widthAnchor.constraint(equalTo: classicStack.widthAnchor).isActive = true
        status.widthAnchor.constraint(equalTo: classicStack.widthAnchor).isActive = true
        status.heightAnchor.constraint(equalToConstant: 23).isActive = true
        editorHost.addSubview(modern); modern.pin(to: editorHost)
        editorHost.addSubview(classicStack); classicStack.pin(to: editorHost)
        modern.onDraftChange = { [weak self] text in self?.draft = text; self?.setModified(true) }
        modern.onCalculate = { [weak self] in self?.calculateDraft() }
        modern.onReuse = { [weak self] text in self?.reuse(text) }
        classic.onTextChange = { [weak self] text in self?.transcript = text; self?.draft = ""; self?.setModified(true) }
        classic.onCalculate = { [weak self] range, advance in self?.calculateLine(range, advance: advance) }
        catalog.onInsert = { [weak self] text in self?.insert(text) }
        catalog.onUnits = { [weak self] in self?.customUnits() }
        appearanceObservation = window.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.updateEditorAppearance() }
        }
        updatePresentation()
        let initial = try engine.request(["op": "reset", "settings": Preferences.shared.settings.engineJSON,
                                          "customUnits": Preferences.shared.units.map(\.json)])
        guard initial.ok else { throw NativeError.message(initial.error ?? L("Der Rechenkern konnte nicht gestartet werden.", "Unable to initialize calculator.")) }
        acceptSnapshot(initial)
        initialized = true
    }
    required init?(coder: NSCoder) { nil }
    func present() { showWindow(nil); window?.makeKeyAndOrderFront(nil); if isClassic { classic.focus() } else { window?.makeFirstResponder(modern.input) } }
    func setModified(_ value: Bool) { modified = value; window?.isDocumentEdited = value; updateTitle() }
    private func updateTitle() {
        window?.title = url?.lastPathComponent ?? L("Unbenannt", "Untitled")
        window?.representedURL = url
    }
    func updateEditorAppearance() {
        let dark = window?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let settings = Preferences.shared.settings
        classic.configure(darkMode: dark, language: settings.language, fontName: settings.classicFont,
                          fontSize: settings.classicFontSize)
        status.drawsBackground = true; status.backgroundColor = classic.backgroundColor
        status.textColor = dark ? NSColor(calibratedWhite: 0.94, alpha: 1) : .black
    }
    func updatePresentation() {
        let modeChanged = classicStack.isHidden == isClassic
        if isClassic && modeChanged {
            classicDraftPrefix = draft.isEmpty ? nil : transcript + (transcript.isEmpty || transcript.hasSuffix("\n") ? "" : "\n")
            transcript = currentDocument; draft = ""; modern.setDraft("")
            classic.setText(transcript, selection: NSRange(location: (transcript as NSString).length, length: 0))
        } else if !isClassic && modeChanged, let prefix = classicDraftPrefix {
            if transcript.hasPrefix(prefix) {
                draft = String(transcript.dropFirst(prefix.count)); transcript = prefix; modern.setDraft(draft)
            }
            classicDraftPrefix = nil
        }
        classicStack.isHidden = !isClassic; modern.isHidden = isClassic
        if isClassic {
            window?.toolbar = nil
        } else if window?.toolbar == nil {
            toolbarItems.removeAll()
            let toolbar = NSToolbar(identifier: "PhyxCalcNativeToolbar")
            toolbar.delegate = self; toolbar.displayMode = .iconOnly; toolbar.allowsUserCustomization = true
            window?.toolbar = toolbar; window?.toolbarStyle = .unified
        }
        updateOverviewLayout()
        modern.updateLanguage(); catalog.updateLanguage(); updateTitle(); updateEditorAppearance()
        for item in toolbarItems.values { item.label = toolbarLabel(item.itemIdentifier.rawValue); item.toolTip = item.label }
        rebuildCards()
        if initialized {
            do { acceptSnapshot(try engine.request(["op": "configure", "settings": Preferences.shared.settings.engineJSON,
                                                    "customUnits": Preferences.shared.units.map(\.json)])) }
            catch { showError(error, for: window) }
        }
    }
    private func updateOverviewLayout() {
        let visible = Preferences.shared.settings.overview
        if visible {
            if catalog.superview !== split {
                split.addArrangedSubview(catalog)
                split.setHoldingPriority(.defaultHigh, forSubviewAt: 1)
            }
            catalog.isHidden = false
        } else {
            // Hiding an NSSplitView child alone leaves its old allocation until
            // another resize. Remove the pane so no divider or placeholder remains.
            catalog.removeFromSuperview()
        }
        split.adjustSubviews()
        splitView(split, resizeSubviewsWithOldSize: split.bounds.size)
        split.needsLayout = true
        split.layoutSubtreeIfNeeded()
    }
    private func acceptSnapshot(_ result: EngineReply) {
        reply = result; catalog.update(result)
        let names = result.catalog("variables").compactMap { $0["name"] as? String ?? $0["symbol"] as? String }.filter { $0 != "#" }
        status.stringValue = L("Variablen: ", "Variables: ") + names.joined(separator: "   ")
    }
    private func run(_ text: String, reset: Bool, operation: String = "evaluate", line: Int = 0, caret: Int = 0, advance: Bool = true, completed: @escaping (EngineReply) -> Void) {
        guard !busy else { return }
        busy = true; modern.setBusy(true); classic.textView.isEditable = false
        let settings = Preferences.shared.settings; let units = Preferences.shared.units; let worker = engine
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Result { try worker.request(["op": operation, "text": text, "reset": reset,
                "line": line, "caret": caret, "advance": advance, "settings": settings.engineJSON, "customUnits": units.map(\.json)]) }
            DispatchQueue.main.async {
                guard let self else { return }
                self.busy = false; self.modern.setBusy(false); self.classic.textView.isEditable = true
                switch result {
                case .success(let response):
                    if let error = response.error, response.transcript.isEmpty && response.events.isEmpty && !response.ok {
                        showError(NativeError.message(error), for: self.window)
                    } else { self.acceptSnapshot(response); completed(response) }
                case .failure(let error): showError(error, for: self.window)
                }
            }
        }
    }
    func calculateDraft() {
        let input = draft
        run(input, reset: false) { [weak self] response in
            guard let self else { return }
            self.rememberUndo()
            if !self.transcript.isEmpty && !self.transcript.hasSuffix("\n") { self.transcript += "\n" }
            self.transcript += response.transcript
            if !self.transcript.hasSuffix("\n") { self.transcript += "\n" }
            self.draft = ""; self.modern.setDraft("")
            self.setModified(true); self.synchronizeViews()
        }
    }
    func calculateLine(_ range: NSRange, advance: Bool) {
        let previous = transcript as NSString
        guard NSMaxRange(range) <= previous.length else { return }
        let line = previous.substring(to: range.location).components(separatedBy: "\n").count - 1
        run(transcript, reset: false, operation: "evaluateLine", line: line, caret: classic.selectedRange.location, advance: advance) { [weak self] result in
            guard let self else { return }
            self.transcript = result.transcript; self.classicDraftPrefix = nil
            let cursor = result.data["caret"] as? Int ?? min(range.location + range.length, (self.transcript as NSString).length)
            self.classic.setText(self.transcript, selection: NSRange(location: cursor, length: 0), registerUndo: true)
            self.classic.focus(); self.setModified(true); self.rebuildCards()
        }
    }
    func recalculate() {
        let text = currentDocument
        run(text, reset: false) { [weak self] response in
            guard let self else { return }
            if !self.isClassic { self.rememberUndo() }
            self.transcript = response.transcript; self.draft = ""; self.modern.setDraft("")
            if self.isClassic { self.classic.setText(self.transcript, registerUndo: true); self.rebuildCards() }
            else { self.synchronizeViews() }
            self.setModified(true)
        }
    }
    private func rememberUndo() {
        let oldText = transcript; let oldDraft = draft
        historyUndo.registerUndo(withTarget: self) { target in
            target.rememberUndo(); target.transcript = oldText; target.draft = oldDraft
            target.modern.setDraft(oldDraft); target.synchronizeViews(); target.setModified(true)
        }
        historyUndo.setActionName(L("Berechnung", "Calculation"))
    }
    func synchronizeViews() { classic.setText(currentDocument); rebuildCards() }
    private func rebuildCards() {
        var entries: [CalculationCard] = []; var input: [String] = []; var output: [String] = []
        func finish() {
            if !output.isEmpty { entries.append(CalculationCard(input: input.joined(separator: "\n"), output: output.joined(separator: "\n"), hasError: output.contains { $0.hasPrefix("=>") })) }
            input = []; output = []
        }
        for line in transcript.components(separatedBy: "\n") {
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("=") { output.append(line) }
            else {
                if !output.isEmpty { finish() }
                if !line.isEmpty { input.append(line) }
            }
        }
        finish(); modern.display(entries)
    }
    private func reuse(_ text: String) {
        rememberUndo()
        if !draft.isEmpty {
            transcript += (transcript.isEmpty || transcript.hasSuffix("\n") ? "" : "\n") + draft + "\n"
        }
        draft = text; modern.setDraft(text); setModified(true); window?.makeFirstResponder(modern.input)
    }
    var canUndo: Bool { isClassic ? classic.textView.undoManager?.canUndo == true : modern.input.undoManager?.canUndo == true || historyUndo.canUndo }
    var canRedo: Bool { isClassic ? classic.textView.undoManager?.canRedo == true : modern.input.undoManager?.canRedo == true || historyUndo.canRedo }
    func undo() {
        if isClassic { classic.textView.undoManager?.undo() }
        else if modern.input.undoManager?.canUndo == true { modern.input.undoManager?.undo() }
        else { historyUndo.undo() }
    }
    func redo() {
        if isClassic { classic.textView.undoManager?.redo() }
        else if modern.input.undoManager?.canRedo == true { modern.input.undoManager?.redo() }
        else { historyUndo.redo() }
    }
    private func insert(_ text: String) {
        let editor: NSTextView = isClassic ? classic.textView : modern.input
        editor.insertText(text, replacementRange: editor.selectedRange()); window?.makeFirstResponder(editor)
    }
    func open(_ file: URL) throws {
        guard !busy else { throw NativeError.message(L("Die Berechnung läuft noch.", "A calculation is still running.")) }
        let text = try String(contentsOf: file, encoding: .utf8)
        transcript = text; draft = ""; url = file; modern.setDraft(""); synchronizeViews(); setModified(false)
        // Rebuild state from the source without overwriting the saved document on open.
        run(text, reset: true) { [weak self] _ in self?.setModified(false) }
    }
    @discardableResult func save(asNew: Bool = false) -> Bool {
        var target = url
        if target == nil || asNew {
            let panel = NSSavePanel(); panel.allowedContentTypes = [.plainText]
            panel.title = L("Dokument sichern", "Save document")
            panel.nameFieldStringValue = url?.lastPathComponent ?? L("Rechnung.txt", "Calculation.txt")
            if let url { panel.directoryURL = url.deletingLastPathComponent() }
            guard panel.runModal() == .OK, let destination = panel.url else { return false }
            target = destination
        }
        do {
            try currentDocument.write(to: target!, atomically: true, encoding: .utf8)
            url = target; setModified(false); NSDocumentController.shared.noteNewRecentDocumentURL(target!); return true
        } catch { showError(error, for: window); return false }
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if busy { NSSound.beep(); return false }
        guard modified else { return true }
        let alert = NSAlert()
        alert.messageText = L("Änderungen sichern?", "Save changes?")
        alert.informativeText = url?.lastPathComponent ?? L("Unbenanntes Dokument", "Untitled document")
        alert.addButton(withTitle: L("Sichern", "Save")); alert.addButton(withTitle: L("Abbrechen", "Cancel"))
        alert.addButton(withTitle: L("Nicht sichern", "Don't Save"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: return save()
        case .alertThirdButtonReturn: return true
        default: return false
        }
    }
    func windowWillClose(_ notification: Notification) { onClose?() }
    func splitView(_ splitView: NSSplitView, constrainMinCoordinate proposedMinimumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat { 340 }
    func splitView(_ splitView: NSSplitView, constrainMaxCoordinate proposedMaximumPosition: CGFloat, ofSubviewAt dividerIndex: Int) -> CGFloat { max(340, splitView.bounds.width - 280) }
    func splitView(_ splitView: NSSplitView, resizeSubviewsWithOldSize oldSize: NSSize) {
        let width = splitView.bounds.width, height = splitView.bounds.height
        if catalog.superview !== split {
            editorHost.frame = NSRect(x: 0, y: 0, width: width, height: height)
        } else {
            let right = min(300, max(0, width - 340 - splitView.dividerThickness))
            let left = max(0, width - right - splitView.dividerThickness)
            editorHost.frame = NSRect(x: 0, y: 0, width: left, height: height)
            catalog.frame = NSRect(x: left + splitView.dividerThickness, y: 0, width: right, height: height)
        }
    }
    func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? { historyUndo }
    func printDocument() {
        classic.setText(currentDocument)
        let operation = NSPrintOperation(view: classic.textView)
        operation.showsPrintPanel = true; operation.run()
    }
    func customUnits() { NativePanels.shared.showUnits(parent: window) }
    func exportLatex() {
        NativeLatexExport.show(parent: window, text: currentDocument,
            variables: reply.catalog("variables").compactMap { $0["name"] as? String ?? $0["symbol"] as? String },
            functions: reply.catalog("functions").compactMap { $0["name"] as? String ?? $0["symbol"] as? String },
            suggestedName: url?.deletingPathExtension().lastPathComponent ?? L("Rechnung", "Calculation"))
    }
    func plot() {
        if reply.catalog("datasets").isEmpty { newPlot() }
        else { NativePanels.shared.showPlot(reply: reply, onNew: { [weak self] in self?.newPlot() }) }
    }
    private func newPlot() {
        NativePlotBuilder.show(parent: window) { [weak self] expression in
            guard let self else { return }
            self.run(expression, reset: false) { [weak self] response in
                guard let self else { return }
                if !self.isClassic { self.rememberUndo() }
                self.transcript += (self.transcript.isEmpty || self.transcript.hasSuffix("\n") ? "" : "\n") + response.transcript
                if self.isClassic { self.classic.setText(self.transcript, registerUndo: true) }
                self.rebuildCards(); self.setModified(true)
                if response.ok { NativePanels.shared.showPlot(reply: response, onNew: { [weak self] in self?.newPlot() }) }
            }
        }
    }
    private func toolbarLabel(_ id: String) -> String {
        switch id {
        case "new": return L("Neu", "New")
        case "open": return L("Öffnen", "Open")
        case "save": return L("Sichern", "Save")
        case "overview": return L("Übersicht", "Overview")
        case "settings": return L("Einstellungen", "Settings")
        case "mode": return L("Darstellung", "Appearance")
        default: return "PhyxCalc neo"
        }
    }
    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarDefaultItemIdentifiers(toolbar) }
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        ["new", "open", "save", NSToolbarItem.Identifier.flexibleSpace.rawValue, "overview", "settings", "mode"].map { NSToolbarItem.Identifier($0) }
    }
    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: id)
        item.label = toolbarLabel(id.rawValue); item.toolTip = item.label; item.target = self
        let icon: String
        switch id.rawValue {
        case "new": icon = "doc.badge.plus"; item.action = #selector(newDocument)
        case "open": icon = "folder"; item.action = #selector(openDocument)
        case "save": icon = "square.and.arrow.down"; item.action = #selector(saveDocument)
        case "overview": icon = "sidebar.right"; item.action = #selector(toggleOverview)
        case "settings": icon = "slider.horizontal.3"; item.action = #selector(settings)
        case "mode": icon = "rectangle.on.rectangle"; item.action = #selector(toggleMode)
        default: return nil
        }
        item.image = NSImage(systemSymbolName: icon, accessibilityDescription: item.label)
        toolbarItems[id] = item; return item
    }
    @objc private func newDocument() { (NSApp.delegate as? NativeAppDelegate)?.newDocument(nil) }
    @objc private func openDocument() { (NSApp.delegate as? NativeAppDelegate)?.openDocument(nil) }
    @objc private func saveDocument() { save() }
    @objc func toggleOverview() {
        Preferences.shared.settings.overview.toggle()
        do { try Preferences.shared.save() } catch { showError(error, for: window) }
    }
    @objc func toggleMode() {
        Preferences.shared.settings.appearance = isClassic ? "modern" : "classic"
        do { try Preferences.shared.save() } catch { showError(error, for: window) }
    }
    @objc private func settings() { NativePanels.shared.showSettings(parent: window) }
}
