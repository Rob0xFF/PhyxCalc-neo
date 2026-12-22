import AppKit

/// Native counterpart of the Classic text surface. All positions are UTF-16,
/// matching NSString, NSTextView and the calculator's source offsets.
@MainActor
final class ClassicEditorView: NSScrollView, NSTextViewDelegate {
    let textView = ClassicTextView(frame: .zero)
    var onTextChange: ((String) -> Void)?
    var onSelectionChange: ((NSRange) -> Void)?
    /// Current line excluding newline; false means keep the caret after calculation.
    var onCalculate: ((NSRange, Bool) -> Void)?

    private var updating = false
    private let editorUndoManager = UndoManager()
    private var editorFont = NSFont(name: "Arial", size: 15) ?? NSFont.systemFont(ofSize: 15)
    private var inputColor = NSColor.classicHex(0x101010)
    private var resultColor = NSColor.classicHex(0x174b9b)
    private var errorColor = NSColor.classicHex(0xb3261e)
    private var paragraph = NSMutableParagraphStyle()

    var text: String {
        get { textView.string }
        set { setText(newValue) }
    }
    var selectedRange: NSRange {
        get { textView.selectedRange() }
        set {
            let range = bounded(newValue, length: (textView.string as NSString).length)
            if textView.selectedRange() != range { textView.setSelectedRange(range) }
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        borderType = .noBorder
        drawsBackground = true
        hasVerticalScroller = true
        hasHorizontalScroller = false
        autohidesScrollers = true
        textView.delegate = self
        textView.isRichText = false
        textView.importsGraphics = false
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.drawsBackground = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.containerSize = NSSize(width: max(frameRect.width, 1), height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.heightTracksTextView = false
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainerInset = NSSize(width: 5, height: 5)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.isAutomaticDataDetectionEnabled = false
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.calculationRequested = { [weak self] advance in
            guard let self else { return }
            self.onCalculate?(self.currentLineRange(), advance)
        }
        documentView = textView
        configure(darkMode: false)
    }

    required init?(coder: NSCoder) { nil }

    func configure(darkMode: Bool, language: String = "de", fontName: String = "Arial", fontSize: CGFloat = 15) {
        let size = max(8, min(fontSize, 72))
        editorFont = NSFont(name: fontName, size: size) ?? NSFont.systemFont(ofSize: size)
        paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.minimumLineHeight = size * 1.2
        paragraph.maximumLineHeight = size * 1.2
        paragraph.paragraphSpacing = 0
        paragraph.paragraphSpacingBefore = 0
        let background = NSColor.classicHex(darkMode ? 0x242522 : 0xfffef5)
        inputColor = NSColor.classicHex(darkMode ? 0xf1efe6 : 0x101010)
        resultColor = NSColor.classicHex(darkMode ? 0x92bcff : 0x174b9b)
        errorColor = NSColor.classicHex(darkMode ? 0xff9b98 : 0xb3261e)
        appearance = NSAppearance(named: darkMode ? .darkAqua : .aqua)
        backgroundColor = background
        contentView.backgroundColor = background
        textView.backgroundColor = background
        textView.insertionPointColor = inputColor
        textView.selectedTextAttributes = [.backgroundColor: NSColor.selectedTextBackgroundColor,
                                           .foregroundColor: NSColor.selectedTextColor]
        textView.setAccessibilityLabel(language == "en" ? "Calculations" : "Rechnungen")
        textView.setAccessibilityHelp(language == "en"
            ? "Return calculates the current line. Shift-Return inserts a new line."
            : "Enter berechnet die aktuelle Zeile. Umschalt-Enter fügt eine neue Zeile ein.")
        updateHighlighting()
    }

    /// Model updates do not echo through onTextChange. Use registerUndo for
    /// calculations, but not when loading a document or changing its appearance.
    func setText(_ newText: String, selection: NSRange? = nil, registerUndo: Bool = false) {
        apply(newText, selection: selection ?? selectedRange, registerUndo: registerUndo, notify: false)
    }

    func focus() {
        window?.makeFirstResponder(textView)
        textView.scrollRangeToVisible(selectedRange)
    }

    func currentLineRange() -> NSRange {
        let source = textView.string as NSString
        let location = min(selectedRange.location, source.length)
        var range = source.lineRange(for: NSRange(location: location, length: 0))
        while range.length > 0 {
            let scalar = source.character(at: NSMaxRange(range) - 1)
            if scalar == 10 || scalar == 13 || scalar == 0x2028 || scalar == 0x2029 {
                range.length -= 1
            } else { break }
        }
        return range
    }

    func textDidChange(_ notification: Notification) {
        guard !updating else { return }
        updateHighlighting()
        onTextChange?(textView.string)
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        guard !updating else { return }
        textView.typingAttributes = defaultAttributes
        onSelectionChange?(selectedRange)
    }

    func undoManager(for view: NSTextView) -> UndoManager? { editorUndoManager }

    private var defaultAttributes: [NSAttributedString.Key: Any] {
        [.font: editorFont, .foregroundColor: inputColor, .paragraphStyle: paragraph]
    }

    private func bounded(_ range: NSRange, length: Int) -> NSRange {
        let start = range.location == NSNotFound ? length : min(range.location, length)
        return NSRange(location: start, length: min(range.length, length - start))
    }

    private func apply(_ newText: String, selection: NSRange, registerUndo: Bool, notify: Bool) {
        let changed = textView.string != newText
        if changed && registerUndo, let manager = textView.undoManager {
            textView.breakUndoCoalescing()
            let oldText = textView.string
            let oldSelection = selectedRange
            let replaying = manager.isUndoing || manager.isRedoing
            if !replaying { manager.beginUndoGrouping() }
            manager.registerUndo(withTarget: self) { target in
                target.apply(oldText, selection: oldSelection, registerUndo: true, notify: true)
            }
            if !replaying { manager.endUndoGrouping() }
        } else if changed {
            // NSTextView's typing undo stores character ranges. Loading or
            // externally replacing the entire document invalidates those ranges.
            // This manager belongs only to Classic; Modern history is separate.
            textView.breakUndoCoalescing()
            editorUndoManager.removeAllActions()
        }
        updating = true
        if changed {
            textView.textStorage?.replaceCharacters(
                in: NSRange(location: 0, length: (textView.string as NSString).length), with: newText)
        }
        textView.setSelectedRange(bounded(selection, length: (newText as NSString).length))
        updating = false
        updateHighlighting()
        if notify {
            onTextChange?(newText)
            onSelectionChange?(selectedRange)
        }
    }

    private func updateHighlighting() {
        guard let storage = textView.textStorage else { return }
        let wasUpdating = updating
        updating = true
        storage.beginEditing()
        storage.setAttributes(defaultAttributes, range: NSRange(location: 0, length: storage.length))
        let source = storage.string as NSString
        var offset = 0
        while offset < source.length {
            let line = source.lineRange(for: NSRange(location: offset, length: 0))
            let trimmed = source.substring(with: line).trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("=>") {
                storage.addAttribute(.foregroundColor, value: errorColor, range: line)
            } else if trimmed.hasPrefix("=") {
                storage.addAttribute(.foregroundColor, value: resultColor, range: line)
            }
            offset = NSMaxRange(line)
        }
        storage.endEditing()
        textView.typingAttributes = defaultAttributes
        updating = wasUpdating
    }
}

@MainActor
final class ClassicTextView: NSTextView {
    var calculationRequested: ((Bool) -> Void)?
    override func keyDown(with event: NSEvent) {
        if (event.keyCode == 36 || event.keyCode == 76), !hasMarkedText() {
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if modifiers.contains(.shift) {
                insertNewlineIgnoringFieldEditor(self)
            } else {
                calculationRequested?(!modifiers.contains(.control) && !modifiers.contains(.command))
            }
            return
        }
        super.keyDown(with: event)
    }
}

private extension NSColor {
    static func classicHex(_ rgb: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((rgb >> 16) & 0xff) / 255,
                green: CGFloat((rgb >> 8) & 0xff) / 255,
                blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
    }
}
