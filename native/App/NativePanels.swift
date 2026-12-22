import AppKit
import WebKit
import UniformTypeIdentifiers

@MainActor
@available(macOS 26.0, *)
final class NativePanels: NSObject, NSWindowDelegate {
    static let shared = NativePanels()
    private var windows: [NSWindowController] = []

    private func panel(_ title: String, size: NSSize, content: NSView) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = title; window.contentView = content; window.delegate = self; window.minSize = NSSize(width: min(500, size.width), height: min(440, size.height))
        window.center(); window.isReleasedWhenClosed = false
        window.isRestorable = false
        let controller = NSWindowController(window: window); windows.append(controller)
        controller.showWindow(nil); window.makeKeyAndOrderFront(nil)
        return window
    }
    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        windows.removeAll { $0.window === window }
    }
    private func validateUnits(_ entries: [UserUnit]) throws {
        let known = Set(Preferences.shared.units.map(\.symbol))
        let reserved = (NSApp.delegate as? NativeAppDelegate)?.documents.reduce(into: Set<String>()) { $0.formUnion($1.reservedSymbols) } ?? []
        if let conflict = entries.first(where: { !known.contains($0.symbol) && reserved.contains($0.symbol) }) {
            throw NativeError.message(L("Das Symbol „\(conflict.symbol)“ wird bereits in einem geöffneten Dokument verwendet.", "The symbol ‘\(conflict.symbol)’ is already used in an open document."))
        }
        try CalculationEngine().validate(entries)
    }

    func showSettings(parent: NSWindow?) {
        let settings = Preferences.shared.settings
        let content = BackgroundView(); let stack = NSStackView()
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 18
        content.addSubview(stack); stack.pin(to: content, inset: 24)
        stack.addArrangedSubview(label(L("Einstellungen", "Settings"), size: 22, weight: .semibold))
        func popup(_ names: [String], selected: Int) -> NSPopUpButton {
            let menu = NSPopUpButton(); menu.addItems(withTitles: names); menu.selectItem(at: selected)
            menu.widthAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true; return menu
        }
        let language = popup(["Deutsch", "English"], selected: settings.language == "en" ? 1 : 0)
        let appearance = popup([L("Modern", "Modern"), L("Klassisch", "Classic")], selected: settings.appearance == "classic" ? 1 : 0)
        let decimal = popup([L("Automatisch", "Automatic"), L("Komma", "Comma"), L("Punkt", "Point")], selected: ["auto", "comma", "point"].firstIndex(of: settings.decimalSeparator) ?? 0)
        let precision = popup((1...21).map(String.init), selected: settings.precision - 1)
        let units = popup([L("Kürzeste Einheit", "Shortest unit"), L("Eingabeeinheit", "Input unit"), L("Basiseinheiten", "Base units")], selected: settings.unitMode - 1)
        let prefixes = NSButton(checkboxWithTitle: L("Einheitenvorsätze verwenden", "Use unit prefixes"), target: nil, action: nil)
        prefixes.state = settings.prefixMode == 1 ? .on : .off
        let fractions = NSButton(checkboxWithTitle: L("Brüche ausgeben", "Display fractions"), target: nil, action: nil)
        fractions.state = settings.fractions ? .on : .off
        let imaginary = popup(["i", "j"], selected: settings.imaginaryUnit == "j" ? 1 : 0)
        let font = NSTextField(string: settings.classicFont)
        let fontSize = popup((8...28).map(String.init), selected: max(0, min(20, Int(settings.classicFontSize) - 8)))
        let rows: [[NSView]] = [
            [label(L("Sprache", "Language")), language],
            [label(L("Darstellung", "Appearance")), appearance],
            [label(L("Dezimalzeichen", "Decimal separator")), decimal],
            [label(L("Ausgabestellen", "Output digits")), precision],
            [label(L("Einheiten", "Units")), units],
            [label(L("Imaginäre Einheit", "Imaginary unit")), imaginary],
            [label(L("Klassische Schrift", "Classic font")), font],
            [label(L("Schriftgröße", "Font size")), fontSize]
        ]
        let grid = NSGridView(views: rows); grid.columnSpacing = 22; grid.rowSpacing = 13
        grid.column(at: 0).xPlacement = .leading; grid.column(at: 1).xPlacement = .fill
        stack.addArrangedSubview(grid); grid.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        stack.addArrangedSubview(prefixes); stack.addArrangedSubview(fractions)
        stack.addArrangedSubview(NSView())
        let actions = NSStackView(); actions.orientation = .horizontal; actions.addArrangedSubview(NSView())
        weak var window: NSWindow?
        let cancel = ActionButton(L("Abbrechen", "Cancel")) { window?.close() }
        cancel.keyEquivalent = "\u{1b}"
        let save = ActionButton(L("Übernehmen", "Apply")) {
            var next = Preferences.shared.settings
            next.language = language.indexOfSelectedItem == 1 ? "en" : "de"
            next.appearance = appearance.indexOfSelectedItem == 1 ? "classic" : "modern"
            next.decimalSeparator = ["auto", "comma", "point"][max(0, decimal.indexOfSelectedItem)]
            next.precision = precision.indexOfSelectedItem + 1; next.unitMode = units.indexOfSelectedItem + 1
            next.prefixMode = prefixes.state == .on ? 1 : 2; next.fractions = fractions.state == .on
            next.imaginaryUnit = imaginary.indexOfSelectedItem == 1 ? "j" : "i"
            next.classicFont = font.stringValue; next.classicFontSize = Double(fontSize.indexOfSelectedItem + 8)
            let old = Preferences.shared.settings; Preferences.shared.settings = next
            do { try Preferences.shared.save(); window?.close() }
            catch { Preferences.shared.settings = old; showError(error, for: window) }
        }
        save.keyEquivalent = "\r"
        actions.addArrangedSubview(cancel); actions.addArrangedSubview(save)
        stack.addArrangedSubview(actions); actions.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        window = panel(L("Einstellungen", "Settings"), size: NSSize(width: 570, height: 590), content: content)
    }

    func showUnits(parent: NSWindow?) {
        let content = BackgroundView(); let stack = NSStackView()
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 14
        content.addSubview(stack); stack.pin(to: content, inset: 22)
        stack.addArrangedSubview(label(L("Eigene Einheiten", "Custom units"), size: 22, weight: .semibold))
        let text = NSTextView(); text.isEditable = false; text.isRichText = false
        text.font = .monospacedSystemFont(ofSize: 13, weight: .regular); text.textContainerInset = NSSize(width: 12, height: 12)
        let scroller = NSScrollView(); scroller.documentView = text; scroller.hasVerticalScroller = true
        stack.addArrangedSubview(scroller); scroller.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        scroller.heightAnchor.constraint(greaterThanOrEqualToConstant: 180).isActive = true
        func refresh() { text.string = Preferences.shared.units.map { "\($0.symbol) = \($0.definition)\n\($0.name)" }.joined(separator: "\n\n") }
        refresh()
        let name = NSTextField(); let symbol = NSTextField(); let definition = NSTextField()
        name.placeholderString = L("Name", "Name"); symbol.placeholderString = "smoot"; definition.placeholderString = "1,7018m"
        let grid = NSGridView(views: [[label(L("Name", "Name")), name], [label(L("Symbol", "Symbol")), symbol], [label(L("Definition", "Definition")), definition]])
        grid.rowSpacing = 10; grid.columnSpacing = 14; grid.column(at: 1).xPlacement = .fill
        stack.addArrangedSubview(grid); grid.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        weak var window: NSWindow?
        let buttons = NSStackView(); buttons.orientation = .horizontal
        let importButton = ActionButton(L("Importieren …", "Import…")) {
            let chooser = NSOpenPanel(); chooser.allowedContentTypes = [.json]; chooser.allowsMultipleSelection = false
            guard chooser.runModal() == .OK, let file = chooser.url else { return }
            do {
                let incoming = try JSONDecoder().decode(Preferences.UnitFile.self, from: Data(contentsOf: file))
                guard incoming.version == 1 else { throw NativeError.invalidUnits }
                let entries = Preferences.shared.units + incoming.units.filter { !Preferences.shared.units.contains($0) }
                try self.validateUnits(entries); try Preferences.shared.saveUnits(entries); refresh()
            } catch { showError(error, for: window) }
        }
        let add = ActionButton(L("Hinzufügen", "Add"), symbol: "plus") {
            let sym = symbol.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let title = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let unit = UserUnit(name: title.isEmpty ? sym : title, symbol: sym, definition: definition.stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
            do {
                let entries = Preferences.shared.units + [unit]
                try self.validateUnits(entries); try Preferences.shared.saveUnits(entries)
                name.stringValue = ""; symbol.stringValue = ""; definition.stringValue = ""; refresh()
            } catch { showError(error, for: window) }
        }
        buttons.addArrangedSubview(importButton); buttons.addArrangedSubview(NSView()); buttons.addArrangedSubview(add)
        stack.addArrangedSubview(buttons); buttons.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        window = panel(L("Eigene Einheiten", "Custom units"), size: NSSize(width: 620, height: 560), content: content)
    }

    func showCredits() {
        let content = BackgroundView(); let stack = NSStackView()
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 16
        content.addSubview(stack); stack.pin(to: content, inset: 24)
        stack.addArrangedSubview(label("PhyxCalc neo \(nativeVersion)", size: 28, weight: .bold))
        let copy = L("Physikalischer Rechner mit Einheiten, Variablen und komplexen Zahlen.\n\nChristian Schirm – ursprüngliches PhyxCalc und Textrechner-Konzept.\nAlexander Poss (Rössler) – C++-Umsetzung.\nRob0xFF – PhyxCalc neo für Mac, iPhone und iPad.\n\n© 2010 Christian Schirm. © 2011 Christian Schirm und Alexander Rössler.\n© 2026 Rob0xFF.\nWeitergabe und Änderungen gemäß GNU GPL 3 oder später.\nBoost Software License 1.0.\n\nOhne Gewährleistung. Die vollständigen Lizenztexte stehen unten.", "Physical calculator with units, variables and complex numbers.\n\nChristian Schirm – original PhyxCalc and text calculator concept.\nAlexander Poss (Rössler) – C++ implementation.\nRob0xFF – PhyxCalc neo for Mac, iPhone and iPad.\n\n© 2010 Christian Schirm. © 2011 Christian Schirm and Alexander Rössler.\n© 2026 Rob0xFF.\nRedistribution and modification under GNU GPL 3 or later.\nBoost Software License 1.0.\n\nWithout warranty. Full license texts are available below.")
        let description = NSTextField(wrappingLabelWithString: copy); description.isSelectable = true
        stack.addArrangedSubview(description); description.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        let text = NSTextView(); text.isEditable = false; text.isRichText = false
        text.font = .monospacedSystemFont(ofSize: 11, weight: .regular); text.textContainerInset = NSSize(width: 10, height: 10)
        let scroll = NSScrollView(); scroll.documentView = text; scroll.hasVerticalScroller = true
        let picker = NSPopUpButton(); picker.addItems(withTitles: ["GPL 3", "Boost License"])
        let load = ActionButton(L("Lizenz anzeigen", "Show license")) {
            let file = picker.indexOfSelectedItem == 0 ? "GPL-3.0" : "BSL-1.0"
            text.string = (try? String(contentsOf: Bundle.main.resourceURL!.appendingPathComponent("licenses/\(file).txt"), encoding: .utf8)) ?? L("Lizenzdatei fehlt.", "License file missing.")
        }
        let actions = NSStackView(views: [picker, load]); actions.orientation = .horizontal
        stack.addArrangedSubview(actions); stack.addArrangedSubview(scroll)
        scroll.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true
        load.handler?()
        _ = panel("Credits", size: NSSize(width: 730, height: 720), content: content)
    }

    func showHelp() {
        let web = WKWebView()
        if let resources = Bundle.main.resourceURL {
            let file = resources.appendingPathComponent("doc/doc_\(Preferences.shared.settings.language).html")
            web.loadFileURL(file, allowingReadAccessTo: resources.appendingPathComponent("doc"))
        }
        _ = panel(L("PhyxCalc-neo-Hilfe", "PhyxCalc neo Help"), size: NSSize(width: 880, height: 700), content: web)
    }

    func showPlot(reply: EngineReply, onNew: (() -> Void)? = nil) {
        NativePlotWindow.show(reply: reply, onNew: onNew)
    }
}
