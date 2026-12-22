import SwiftUI
import Foundation
// Explicit property-wrapper spelling also works with the Command Line Tools
// SDK, which exposes the newer State macro without shipping its plugin.
typealias NeoViewState<Value> = SwiftUI.State<Value>
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

enum NeoEditorRange {
    static func bounded(_ selection: NSRange, in text: String) -> NSRange {
        let length = (text as NSString).length
        let start = selection.location == NSNotFound ? length : min(selection.location, length)
        return NSRange(location: start, length: min(selection.length, length - start))
    }
    static func currentLine(in text: String, selection: NSRange) -> NSRange {
        let source = text as NSString
        var range = source.lineRange(for: NSRange(location: bounded(selection, in: text).location, length: 0))
        while range.length > 0 && [10, 13, 0x2028, 0x2029].contains(Int(source.character(at: NSMaxRange(range) - 1))) { range.length -= 1 }
        return range
    }
}

/// A literal UTF-16 text surface, matching the unchanged calculator's offsets.
/// Return calculates; Shift-Return inserts a line; Command/Control-Return keeps
/// the caret. Model-level calculation undo belongs to NeoStore.
@MainActor
struct NeoEditor {
    @Binding var text: String
    @Binding var selection: NSRange
    var classic = false
    var fontName = "Arial"
    var fontSize: CGFloat = 15
    var language = "de"
    var isEditable = true
    var keyboardAccessory = true
    var calculatesOnReturn = true
    var onCalculate: (NSRange, Bool) -> Void
    @Environment(\.colorScheme) private var colorScheme
    init(text: Binding<String>, selection: Binding<NSRange>, classic: Bool = false,
         fontName: String = "Arial", fontSize: CGFloat = 15, language: String = "de",
         isEditable: Bool = true, keyboardAccessory: Bool = true, calculatesOnReturn: Bool = true,
         onCalculate: @escaping (NSRange, Bool) -> Void) {
        _text = text; _selection = selection; self.classic = classic; self.fontName = fontName
        self.fontSize = fontSize; self.language = language; self.isEditable = isEditable
        self.keyboardAccessory = keyboardAccessory; self.calculatesOnReturn = calculatesOnReturn; self.onCalculate = onCalculate
    }
    fileprivate var dark: Bool { colorScheme == .dark }
    fileprivate var effectiveSize: CGFloat { min(72, max(8, fontSize)) }
    fileprivate var backgroundHex: UInt32 { dark ? 0x242522 : 0xfffef5 }
    fileprivate var textHex: UInt32 { dark ? 0xf1efe6 : 0x101010 }
    fileprivate var resultHex: UInt32 { dark ? 0x92bcff : 0x174b9b }
    fileprivate var errorHex: UInt32 { dark ? 0xff9b98 : 0xb3261e }
}

#if os(iOS)
extension NeoEditor: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> NeoUIKitTextView {
        let view = NeoUIKitTextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.isEditable = isEditable; view.isSelectable = true
        view.autocorrectionType = .no; view.autocapitalizationType = .none; view.spellCheckingType = .no
        view.smartQuotesType = .no; view.smartDashesType = .no; view.smartInsertDeleteType = .no
        view.keyboardType = .default; view.returnKeyType = .default
        view.textContentType = nil
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = false
        view.alwaysBounceVertical = true
        view.calculationRequested = { [weak coordinator = context.coordinator, weak view] advance in
            guard let coordinator, let view else { return }
            coordinator.calculate(view, advance: advance)
        }
        context.coordinator.configure(view)
        return view
    }
    func updateUIView(_ view: NeoUIKitTextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self; coordinator.updating = true
        if view.text != text {
            view.undoManager?.removeAllActions()
            view.text = text
        }
        let range = NeoEditorRange.bounded(selection, in: text)
        if view.selectedRange != range { view.selectedRange = range; view.scrollRangeToVisible(range) }
        coordinator.configure(view)
        coordinator.updating = false
    }

    @MainActor final class Coordinator: NSObject, UITextViewDelegate {
        var parent: NeoEditor
        var updating = false
        private var accessoryLanguage: String?
        init(_ parent: NeoEditor) { self.parent = parent }
        func configure(_ view: NeoUIKitTextView) {
            let prior = updating; updating = true
            defer { updating = prior }
            view.isEditable = parent.isEditable
            view.calculatesOnReturn = parent.calculatesOnReturn
            view.font = parent.classic ? UIFont(name: parent.fontName, size: parent.effectiveSize) ?? .systemFont(ofSize: parent.effectiveSize)
                : .monospacedSystemFont(ofSize: parent.effectiveSize, weight: .regular)
            view.backgroundColor = parent.classic ? UIColor.neoHex(parent.backgroundHex) : .clear
            view.textColor = parent.classic ? .neoHex(parent.textHex) : .label
            view.tintColor = parent.classic ? .neoHex(parent.textHex) : .systemBlue
            view.textContainerInset = UIEdgeInsets(top: parent.classic ? 5 : 8, left: parent.classic ? 5 : 8,
                                                 bottom: parent.classic ? 5 : 8, right: parent.classic ? 5 : 8)
            view.accessibilityLabel = parent.language == "en" ? "Calculations" : "Rechnungen"
            view.accessibilityIdentifier = parent.calculatesOnReturn ? (parent.classic ? "classic-editor" : "formula-input") : "source-editor"
            view.accessibilityHint = parent.language == "en" ? "Return calculates. Shift-Return inserts a line." : "Enter berechnet. Umschalt-Enter fügt eine Zeile ein."
            highlight(view)
            if parent.keyboardAccessory {
                if accessoryLanguage != parent.language || view.inputAccessoryView == nil {
                    accessoryLanguage = parent.language
                    let toolbar = UIToolbar(); toolbar.sizeToFit()
                    toolbar.items = [
                        UIBarButtonItem(title: parent.language == "en" ? "New line" : "Neue Zeile", style: .plain, target: view, action: #selector(NeoUIKitTextView.insertLineBreak)),
                        UIBarButtonItem(systemItem: .flexibleSpace),
                        UIBarButtonItem(title: parent.language == "en" ? "Calculate" : "Berechnen", style: .prominent, target: view, action: #selector(NeoUIKitTextView.calculateAndAdvance)),
                        UIBarButtonItem(image: UIImage(systemName: "keyboard.chevron.compact.down"), style: .plain, target: view, action: #selector(NeoUIKitTextView.dismissKeyboard))
                    ]
                    view.inputAccessoryView = toolbar
                }
            } else { view.inputAccessoryView = nil; accessoryLanguage = nil }
        }
        private func highlight(_ view: NeoUIKitTextView) {
            let paragraph = NSMutableParagraphStyle(); paragraph.lineBreakMode = .byWordWrapping
            if parent.classic { paragraph.minimumLineHeight = parent.effectiveSize * 1.2; paragraph.maximumLineHeight = parent.effectiveSize * 1.2 }
            let font = parent.classic ? UIFont(name: parent.fontName, size: parent.effectiveSize) ?? .systemFont(ofSize: parent.effectiveSize)
                : .monospacedSystemFont(ofSize: parent.effectiveSize, weight: .regular)
            let color: UIColor = parent.classic ? .neoHex(parent.textHex) : .label
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
            let storage = view.textStorage
            storage.beginEditing(); storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
            if parent.classic {
                let string = storage.string as NSString
                var offset = 0
                while offset < string.length {
                    let line = string.lineRange(for: NSRange(location: offset, length: 0))
                    let value = string.substring(with: line).trimmingCharacters(in: .whitespacesAndNewlines)
                    if value.hasPrefix("=") {
                        storage.addAttribute(.foregroundColor, value: UIColor.neoHex(value.hasPrefix("=>") ? parent.errorHex : parent.resultHex), range: line)
                    }
                    offset = NSMaxRange(line)
                }
            }
            storage.endEditing(); view.typingAttributes = attributes
        }
        func textViewDidChange(_ textView: UITextView) {
            guard !updating, let view = textView as? NeoUIKitTextView else { return }
            updating = true; highlight(view); updating = false
            parent.text = view.text; parent.selection = view.selectedRange
        }
        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !updating else { return }
            parent.selection = textView.selectedRange
        }
        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            guard let view = textView as? NeoUIKitTextView else { return true }
            if parent.calculatesOnReturn, (text == "\n" || text == "\r"), !view.insertingLineBreak, textView.markedTextRange == nil {
                calculate(view, advance: true); return false
            }
            return true
        }
        func calculate(_ view: NeoUIKitTextView, advance: Bool) {
            guard parent.isEditable, view.markedTextRange == nil else { return }
            parent.text = view.text; parent.selection = view.selectedRange
            parent.onCalculate(NeoEditorRange.currentLine(in: view.text, selection: view.selectedRange), advance)
        }
    }
}

@MainActor
final class NeoUIKitTextView: UITextView {
    var calculationRequested: ((Bool) -> Void)?
    var insertingLineBreak = false
    var calculatesOnReturn = true
    override var keyCommands: [UIKeyCommand]? {
        guard calculatesOnReturn else { return super.keyCommands }
        let shift = UIKeyCommand(input: "\r", modifierFlags: .shift, action: #selector(insertLineBreak))
        let command = UIKeyCommand(input: "\r", modifierFlags: .command, action: #selector(calculateKeepingCaret))
        let control = UIKeyCommand(input: "\r", modifierFlags: .control, action: #selector(calculateKeepingCaret))
        for key in [shift, command, control] { key.wantsPriorityOverSystemBehavior = true }
        return [shift, command, control] + (super.keyCommands ?? [])
    }
    @objc func insertLineBreak() {
        guard isEditable else { return }
        insertingLineBreak = true; insertText("\n"); insertingLineBreak = false
    }
    @objc func calculateAndAdvance() { calculationRequested?(true) }
    @objc private func calculateKeepingCaret() { calculationRequested?(false) }
    @objc func dismissKeyboard() { resignFirstResponder() }
}
private extension UIColor {
    static func neoHex(_ value: UInt32) -> UIColor {
        UIColor(red: CGFloat(value >> 16 & 255) / 255, green: CGFloat(value >> 8 & 255) / 255, blue: CGFloat(value & 255) / 255, alpha: 1)
    }
}
#elseif os(macOS)
extension NeoEditor: NSViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView(); scroll.borderType = .noBorder; scroll.hasVerticalScroller = true; scroll.autohidesScrollers = true
        let view = NeoAppKitTextView(); view.delegate = context.coordinator
        view.isRichText = false; view.isEditable = isEditable; view.allowsUndo = true; view.usesFindBar = true
        view.isAutomaticQuoteSubstitutionEnabled = false; view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false; view.isAutomaticSpellingCorrectionEnabled = false
        view.isContinuousSpellCheckingEnabled = false; view.isGrammarCheckingEnabled = false
        view.isAutomaticLinkDetectionEnabled = false; view.isAutomaticDataDetectionEnabled = false
        view.isVerticallyResizable = true; view.isHorizontallyResizable = false; view.autoresizingMask = [.width]
        view.textContainer?.widthTracksTextView = true; view.textContainer?.lineFragmentPadding = 0
        view.minSize = .zero; view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        view.calculationRequested = { [weak coordinator = context.coordinator, weak view] advance in
            guard let coordinator, let view else { return }
            coordinator.parent.onCalculate(NeoEditorRange.currentLine(in: view.string, selection: view.selectedRange()), advance)
        }
        scroll.documentView = view; context.coordinator.configure(scroll)
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? NeoAppKitTextView else { return }
        let coordinator = context.coordinator; coordinator.parent = self; coordinator.updating = true
        if view.string != text { view.undoManager?.removeAllActions(); view.string = text }
        let range = NeoEditorRange.bounded(selection, in: text)
        if view.selectedRange() != range { view.setSelectedRange(range); view.scrollRangeToVisible(range) }
        coordinator.configure(scroll); coordinator.updating = false
    }
    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: NeoEditor; var updating = false
        private let history = UndoManager()
        init(_ parent: NeoEditor) { self.parent = parent }
        func undoManager(for view: NSTextView) -> UndoManager? { history }
        func configure(_ scroll: NSScrollView) {
            guard let view = scroll.documentView as? NeoAppKitTextView else { return }
            let prior = updating; updating = true; defer { updating = prior }
            view.isEditable = parent.isEditable
            view.calculatesOnReturn = parent.calculatesOnReturn
            view.font = parent.classic ? NSFont(name: parent.fontName, size: parent.effectiveSize) ?? .systemFont(ofSize: parent.effectiveSize)
                : .monospacedSystemFont(ofSize: parent.effectiveSize, weight: .regular)
            let background: NSColor = parent.classic ? .neoHex(parent.backgroundHex) : .clear
            scroll.backgroundColor = background; view.backgroundColor = background; scroll.drawsBackground = parent.classic; view.drawsBackground = parent.classic
            let color: NSColor = parent.classic ? .neoHex(parent.textHex) : .labelColor
            view.textColor = color; view.insertionPointColor = color
            view.textContainerInset = NSSize(width: parent.classic ? 5 : 8, height: parent.classic ? 5 : 8)
            view.setAccessibilityLabel(parent.language == "en" ? "Calculations" : "Rechnungen")
            highlight(view)
        }
        private func highlight(_ view: NSTextView) {
            guard let storage = view.textStorage else { return }
            let paragraph = NSMutableParagraphStyle(); paragraph.lineBreakMode = .byWordWrapping
            if parent.classic { paragraph.minimumLineHeight = parent.effectiveSize * 1.2; paragraph.maximumLineHeight = parent.effectiveSize * 1.2 }
            let font = parent.classic ? NSFont(name: parent.fontName, size: parent.effectiveSize) ?? .systemFont(ofSize: parent.effectiveSize)
                : .monospacedSystemFont(ofSize: parent.effectiveSize, weight: .regular)
            let color: NSColor = parent.classic ? .neoHex(parent.textHex) : .labelColor
            let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
            storage.beginEditing(); storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
            if parent.classic {
                let source = storage.string as NSString; var offset = 0
                while offset < source.length {
                    let line = source.lineRange(for: NSRange(location: offset, length: 0))
                    let value = source.substring(with: line).trimmingCharacters(in: .whitespacesAndNewlines)
                    if value.hasPrefix("=") { storage.addAttribute(.foregroundColor, value: NSColor.neoHex(value.hasPrefix("=>") ? parent.errorHex : parent.resultHex), range: line) }
                    offset = NSMaxRange(line)
                }
            }
            storage.endEditing(); view.typingAttributes = attributes
        }
        func textDidChange(_ notification: Notification) {
            guard !updating, let view = notification.object as? NSTextView else { return }
            updating = true; highlight(view); updating = false
            parent.text = view.string; parent.selection = view.selectedRange()
        }
        func textViewDidChangeSelection(_ notification: Notification) {
            guard !updating, let view = notification.object as? NSTextView else { return }
            parent.selection = view.selectedRange()
        }
    }
}
@MainActor
final class NeoAppKitTextView: NSTextView {
    var calculationRequested: ((Bool) -> Void)?
    var calculatesOnReturn = true
    override func keyDown(with event: NSEvent) {
        if calculatesOnReturn, (event.keyCode == 36 || event.keyCode == 76), !hasMarkedText() {
            if event.modifierFlags.contains(.shift) { insertNewlineIgnoringFieldEditor(self) }
            else if isEditable { calculationRequested?(!event.modifierFlags.contains(.command) && !event.modifierFlags.contains(.control)) }
            return
        }
        super.keyDown(with: event)
    }
}
private extension NSColor {
    static func neoHex(_ value: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat(value >> 16 & 255) / 255, green: CGFloat(value >> 8 & 255) / 255, blue: CGFloat(value & 255) / 255, alpha: 1)
    }
}
#endif
