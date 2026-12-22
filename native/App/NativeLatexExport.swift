import AppKit
import UniformTypeIdentifiers

/// Native, editable export preview. Formatting is intentionally independent of
/// the calculator, and copying/saving always uses the text currently visible.
@MainActor
@available(macOS 26.0, *)
final class NativeLatexExport: NSWindowController, NSWindowDelegate, NSTextViewDelegate {
    private static var openExports: [ObjectIdentifier: NativeLatexExport] = [:]
    let codeView = NSTextView()
    let documentToggle = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let suggestedName: String

    @discardableResult
    static func show(parent: NSWindow?, text: String, variables: [String] = [], functions: [String] = [],
                     suggestedName: String = "PhyxCalc neo") -> NativeLatexExport {
        let controller = NativeLatexExport(text: text, variables: variables, functions: functions, suggestedName: suggestedName)
        openExports[ObjectIdentifier(controller)] = controller
        guard let window = controller.window else { return controller }
        window.appearance = parent?.appearance
        window.center(); controller.showWindow(nil); window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(controller.codeView)
        return controller
    }

    private init(text: String, variables: [String], functions: [String], suggestedName: String) {
        self.suggestedName = suggestedName
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 560),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        super.init(window: window)
        window.title = L("LaTeX exportieren", "Export LaTeX")
        window.contentMinSize = NSSize(width: 520, height: 360)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.delegate = self
        buildContent()
        codeView.string = NativeLatexFormatter.format(text, variables: variables, functions: functions)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func buildContent() {
        let content = BackgroundView()
        let stack = NSStackView(); stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 14
        content.addSubview(stack); stack.pin(to: content, inset: 20)
        window?.contentView = content
        let heading = NSStackView(views: [label(L("Vorschau", "Preview"), size: 18, weight: .semibold), NSView(), documentToggle])
        heading.orientation = .horizontal; heading.spacing = 14
        documentToggle.title = L("Vollständiges Dokument", "Complete document")
        documentToggle.identifier = NSUserInterfaceItemIdentifier("latex-complete-document")
        documentToggle.target = self; documentToggle.action = #selector(toggleDocument)
        stack.addArrangedSubview(heading); heading.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        codeView.isRichText = false
        codeView.delegate = self
        codeView.isEditable = true; codeView.isSelectable = true; codeView.allowsUndo = true
        codeView.usesFindBar = true
        codeView.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        codeView.textColor = .textColor; codeView.backgroundColor = .textBackgroundColor
        codeView.insertionPointColor = .textColor
        codeView.textContainerInset = NSSize(width: 12, height: 12)
        codeView.isAutomaticQuoteSubstitutionEnabled = false; codeView.isAutomaticDashSubstitutionEnabled = false
        codeView.isAutomaticTextReplacementEnabled = false; codeView.isAutomaticSpellingCorrectionEnabled = false
        codeView.isContinuousSpellCheckingEnabled = false; codeView.isGrammarCheckingEnabled = false
        codeView.isAutomaticLinkDetectionEnabled = false; codeView.isAutomaticDataDetectionEnabled = false
        codeView.isVerticallyResizable = true; codeView.isHorizontallyResizable = false
        codeView.autoresizingMask = [.width]; codeView.textContainer?.widthTracksTextView = true
        codeView.minSize = .zero; codeView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        codeView.identifier = NSUserInterfaceItemIdentifier("latex-preview")
        codeView.setAccessibilityLabel(L("LaTeX-Code", "LaTeX code"))
        let scroll = NSScrollView(); scroll.documentView = codeView
        scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true; scroll.borderType = .bezelBorder
        stack.addArrangedSubview(scroll)
        scroll.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 190).isActive = true

        let hint = NSTextField(wrappingLabelWithString: L("Formeln benötigen amsmath. Vollständige Dokumente mit LuaLaTeX oder XeLaTeX setzen.",
                                                        "Formulas require amsmath. Typeset complete documents with LuaLaTeX or XeLaTeX."))
        hint.font = .systemFont(ofSize: 11); hint.textColor = .secondaryLabelColor
        stack.addArrangedSubview(hint); hint.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        let close = ActionButton(L("Schließen", "Close")) { [weak self] in self?.dismiss() }
        close.keyEquivalent = "\u{1b}"
        let copy = ActionButton(L("Kopieren", "Copy"), symbol: "doc.on.doc") { [weak self] in self?.copyCode() }
        copy.identifier = NSUserInterfaceItemIdentifier("latex-copy")
        let save = ActionButton(L("Exportieren …", "Export…"), symbol: "square.and.arrow.up") { [weak self] in self?.exportFile() }
        save.identifier = NSUserInterfaceItemIdentifier("latex-export")
        let actions = NSStackView(views: [close, NSView(), copy, save]); actions.orientation = .horizontal; actions.spacing = 10
        stack.addArrangedSubview(actions); actions.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        codeView.nextKeyView = documentToggle; documentToggle.nextKeyView = copy; copy.nextKeyView = save; save.nextKeyView = close
    }

    @objc private func toggleDocument() {
        let previous = codeView.string
        let next: String
        if documentToggle.state == .on { next = NativeLatexFormatter.document(previous) }
        else { next = NativeLatexFormatter.fragment(fromDocument: previous) ?? previous }
        codeView.breakUndoCoalescing()
        codeView.insertText(next, replacementRange: NSRange(location: 0, length: (previous as NSString).length))
        codeView.breakUndoCoalescing()
        codeView.setSelectedRange(NSRange(location: 0, length: 0))
        codeView.scrollRangeToVisible(NSRange(location: 0, length: 0))
    }

    func textDidChange(_ notification: Notification) {
        documentToggle.state = NativeLatexFormatter.fragment(fromDocument: codeView.string) == nil ? .off : .on
    }

    func copyCode(to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents(); pasteboard.setString(codeView.string, forType: .string)
    }

    func writeCode(to url: URL) throws {
        try codeView.string.write(to: url, atomically: true, encoding: .utf8)
    }

    private func exportFile() {
        guard let window else { return }
        let panel = NSSavePanel()
        panel.title = L("LaTeX exportieren", "Export LaTeX")
        panel.allowedContentTypes = [UTType(filenameExtension: "tex") ?? .plainText]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = (suggestedName as NSString).deletingPathExtension + ".tex"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let self, let url = panel.url else { return }
            do { try self.writeCode(to: url) }
            catch { showError(error, for: window) }
        }
    }

    func dismiss() {
        guard let window else { return }
        if let parent = window.sheetParent { parent.endSheet(window) }
        window.close()
    }
    func windowWillClose(_ notification: Notification) {
        Self.openExports.removeValue(forKey: ObjectIdentifier(self))
    }
}
