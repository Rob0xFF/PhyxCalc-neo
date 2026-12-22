import AppKit
import UniformTypeIdentifiers

@MainActor
@available(macOS 26.0, *)
final class NativeAppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    var documents: [DocumentWindow] = []
    var active: DocumentWindow? { documents.first { $0.window === NSApp.mainWindow || $0.window === NSApp.keyWindow } ?? documents.last }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Preferences.shared.onChange = { [weak self] in
            guard let self else { return }
            self.buildMenus(); self.documents.forEach { $0.updatePresentation() }
        }
        buildMenus()
        if documents.isEmpty { newDocument(nil) }
        if let message = Preferences.shared.loadError { showError(NativeError.message(message)) }
        NSApp.activate(ignoringOtherApps: true)
        if CommandLine.arguments.contains("--ui-check") {
            NativeUICheck.run(self)
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldSaveApplicationState(_ app: NSApplication) -> Bool { false }
    func applicationShouldRestoreApplicationState(_ app: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { newDocument(nil) }; return true
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        for document in documents {
            if let window = document.window, !document.windowShouldClose(window) { return .terminateCancel }
        }
        return .terminateNow
    }
    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        for filename in filenames { openFile(URL(fileURLWithPath: filename)) }
        sender.reply(toOpenOrPrint: .success)
    }
    @objc func newDocument(_ sender: Any?) {
        do {
            let document = try DocumentWindow(createDocument: true); documents.append(document)
            document.onClose = { [weak self, weak document] in self?.documents.removeAll { $0 === document } }
            document.present()
        } catch { showError(error) }
    }
    func openFile(_ url: URL) {
        if let existing = documents.first(where: { $0.url?.standardizedFileURL == url.standardizedFileURL }) { existing.present(); return }
        do {
            let document = try DocumentWindow(createDocument: true); try document.open(url); documents.append(document)
            document.onClose = { [weak self, weak document] in self?.documents.removeAll { $0 === document } }
            document.present(); NSDocumentController.shared.noteNewRecentDocumentURL(url)
        } catch { showError(error) }
    }
    @objc func openDocument(_ sender: Any?) {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.plainText]; panel.allowsMultipleSelection = true
        if panel.runModal() == .OK { panel.urls.forEach(openFile) }
    }
    @objc func save(_ sender: Any?) { active?.save() }
    @objc func saveAs(_ sender: Any?) { active?.save(asNew: true) }
    @objc func recalculate(_ sender: Any?) { active?.recalculate() }
    @objc func calculate(_ sender: Any?) {
        guard let active else { return }
        if active.isClassic { active.calculateLine(active.classic.currentLineRange(), advance: false) }
        else { active.calculateDraft() }
    }
    @objc func toggleOverview(_ sender: Any?) { active?.toggleOverview() }
    @objc func modernMode(_ sender: Any?) { setMode("modern") }
    @objc func classicMode(_ sender: Any?) { setMode("classic") }
    private func setMode(_ mode: String) {
        Preferences.shared.settings.appearance = mode
        do { try Preferences.shared.save() } catch { showError(error) }
    }
    @objc func settings(_ sender: Any?) { NativePanels.shared.showSettings(parent: active?.window) }
    @objc func units(_ sender: Any?) { NativePanels.shared.showUnits(parent: active?.window) }
    @objc func credits(_ sender: Any?) { NativePanels.shared.showCredits() }
    @objc func help(_ sender: Any?) { NativePanels.shared.showHelp() }
    @objc func plot(_ sender: Any?) { active?.plot() }
    @objc func exportLatex(_ sender: Any?) { active?.exportLatex() }
    @objc func printDocument(_ sender: Any?) { active?.printDocument() }
    @objc func undo(_ sender: Any?) {
        if let active, NSApp.keyWindow === active.window { active.undo() }
        else { (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.undo() }
    }
    @objc func redo(_ sender: Any?) {
        if let active, NSApp.keyWindow === active.window { active.redo() }
        else { (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.redo() }
    }

    func buildMenus() {
        let bar = NSMenu()
        func menu(_ title: String) -> NSMenu {
            let entry = NSMenuItem(); entry.title = title; let submenu = NSMenu(title: title); entry.submenu = submenu
            bar.addItem(entry); return submenu
        }
        func item(_ menu: NSMenu, _ title: String, _ action: Selector, _ key: String = "", target: AnyObject? = nil, shift: Bool = false) {
            let entry = NSMenuItem(title: title, action: action, keyEquivalent: key)
            entry.target = target
            if shift { entry.keyEquivalentModifierMask = [.command, .shift] }
            menu.addItem(entry)
        }
        let app = menu("PhyxCalc neo")
        item(app, L("Über PhyxCalc neo", "About PhyxCalc neo"), #selector(credits), target: self)
        app.addItem(.separator()); item(app, L("Einstellungen …", "Settings…"), #selector(settings), ",", target: self)
        app.addItem(.separator())
        let services = NSMenuItem(title: L("Dienste", "Services"), action: nil, keyEquivalent: "")
        services.submenu = NSMenu(); app.addItem(services); NSApp.servicesMenu = services.submenu
        item(app, L("PhyxCalc neo ausblenden", "Hide PhyxCalc neo"), #selector(NSApplication.hide(_:)), "h")
        item(app, L("Alle einblenden", "Show All"), #selector(NSApplication.unhideAllApplications(_:)))
        app.addItem(.separator()); item(app, L("PhyxCalc neo beenden", "Quit PhyxCalc neo"), #selector(NSApplication.terminate(_:)), "q")
        let file = menu(L("Datei", "File"))
        item(file, L("Neu", "New"), #selector(newDocument), "n", target: self)
        item(file, L("Öffnen …", "Open…"), #selector(openDocument), "o", target: self)
        file.addItem(.separator()); item(file, L("Schließen", "Close"), #selector(NSWindow.performClose(_:)), "w")
        item(file, L("Sichern", "Save"), #selector(save), "s", target: self)
        item(file, L("Sichern unter …", "Save As…"), #selector(saveAs), "s", target: self, shift: true)
        item(file, L("LaTeX exportieren …", "Export LaTeX…"), #selector(exportLatex), "e", target: self, shift: true)
        file.addItem(.separator()); item(file, L("Drucken …", "Print…"), #selector(printDocument), "p", target: self)
        let edit = menu(L("Bearbeiten", "Edit"))
        item(edit, L("Widerrufen", "Undo"), #selector(undo), "z", target: self)
        item(edit, L("Wiederholen", "Redo"), #selector(redo), "z", target: self, shift: true)
        edit.addItem(.separator()); item(edit, L("Ausschneiden", "Cut"), #selector(NSText.cut(_:)), "x")
        item(edit, L("Kopieren", "Copy"), #selector(NSText.copy(_:)), "c")
        item(edit, L("Einsetzen", "Paste"), #selector(NSText.paste(_:)), "v")
        item(edit, L("Alles auswählen", "Select All"), #selector(NSText.selectAll(_:)), "a")
        let calc = menu(L("Berechnung", "Calculation"))
        item(calc, L("Berechnen", "Calculate"), #selector(calculate), "\r", target: self)
        item(calc, L("Alles neu berechnen", "Recalculate All"), #selector(recalculate), "r", target: self)
        item(calc, L("Diagramm …", "Plot…"), #selector(plot), target: self)
        let view = menu(L("Ansicht", "View"))
        item(view, L("Übersicht", "Overview"), #selector(toggleOverview), "i", target: self)
        view.addItem(.separator()); item(view, L("Modern", "Modern"), #selector(modernMode), target: self)
        item(view, L("Klassisch", "Classic"), #selector(classicMode), target: self)
        let tools = menu(L("Werkzeuge", "Tools")); item(tools, L("Eigene Einheiten …", "Custom units…"), #selector(units), target: self)
        let window = menu(L("Fenster", "Window")); NSApp.windowsMenu = window
        item(window, L("Im Dock ablegen", "Minimize"), #selector(NSWindow.performMiniaturize(_:)), "m")
        item(window, L("Zoomen", "Zoom"), #selector(NSWindow.performZoom(_:)))
        let helpMenu = menu(L("Hilfe", "Help")); NSApp.helpMenu = helpMenu
        item(helpMenu, L("PhyxCalc-neo-Hilfe", "PhyxCalc neo Help"), #selector(help), "?", target: self)
        item(helpMenu, "Credits", #selector(credits), target: self)
        NSApp.mainMenu = bar
    }
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(undo) {
            return NSApp.keyWindow === active?.window ? active?.canUndo == true : (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.canUndo == true
        }
        if menuItem.action == #selector(redo) {
            return NSApp.keyWindow === active?.window ? active?.canRedo == true : (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.canRedo == true
        }
        if menuItem.action == #selector(classicMode) { menuItem.state = Preferences.shared.settings.appearance == "classic" ? .on : .off }
        if menuItem.action == #selector(modernMode) { menuItem.state = Preferences.shared.settings.appearance == "modern" ? .on : .off }
        if menuItem.action == #selector(toggleOverview) { menuItem.state = Preferences.shared.settings.overview ? .on : .off }
        let documentActions = [#selector(save), #selector(saveAs), #selector(recalculate), #selector(calculate), #selector(plot), #selector(printDocument), #selector(exportLatex)]
        if let action = menuItem.action, documentActions.contains(action) { return active != nil && active?.busy == false }
        return true
    }
}

@main
@MainActor
struct PhyxCalcNativeApp {
    static func main() {
        if CommandLine.arguments.contains("--smoke-test") {
            do {
                let result = try CalculationEngine().evaluate("9007199254740993-9007199254740992\n1,5m->cm", reset: true, settings: NativeSettings(), units: [])
                guard result.ok, result.transcript.contains("=1\n"), result.transcript.contains("150cm") else { throw NativeError.invalidResponse }
                print("PhyxCalc neo \(nativeVersion): native engine start and precision verified")
                exit(0)
            } catch { fputs("\(error)\n", stderr); exit(1) }
        }
        guard #available(macOS 26.0, *) else { fputs("PhyxCalc neo requires macOS 26 or newer.\n", stderr); exit(1) }
        if CommandLine.arguments.contains("--ui-check") {
            var defaults = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
            defaults["ApplePersistenceIgnoreState"] = true
            defaults["NSQuitAlwaysKeepsWindows"] = false
            UserDefaults.standard.setVolatileDomain(defaults, forName: UserDefaults.argumentDomain)
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let delegate = NativeAppDelegate(); app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
