import AppKit

/// Exercises the actual native window classes with an isolated preferences
/// directory. This entry point is only invoked by the explicit --ui-check flag.
@available(macOS 26.0, *)
@MainActor
enum NativeUICheck {
    private static var checks = 0
    private static var failures = 0
    private static var directory = URL(fileURLWithPath: NSTemporaryDirectory())

    static func run(_ app: NativeAppDelegate) {
        Task { @MainActor in await execute(app) }
    }

    private static func execute(_ app: NativeAppDelegate) async {
        guard let isolated = ProcessInfo.processInfo.environment["PHYX_NATIVE_DATA_DIR"], !isolated.isEmpty else {
            fputs("UI checks require PHYX_NATIVE_DATA_DIR; real preferences were not changed.\n", stderr)
            exit(2)
        }
        directory = URL(fileURLWithPath: ProcessInfo.processInfo.environment["PHYX_NATIVE_QA_DIR"] ?? isolated)
        do { try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
        catch { fputs("Unable to create QA output directory: \(error)\n", stderr); exit(2) }
        guard let document = app.active, let window = document.window else {
            fputs("No native document window\n", stderr); exit(2)
        }

        if let phase = ProcessInfo.processInfo.environment["PHYX_NATIVE_QA_PHASE"] {
            check(document.isClassic == (phase == "classic"), "\(phase) persists across a new process")
            check(Preferences.shared.units.contains { $0.symbol == "uiSmoot" }, "custom unit persists across a new process")
            do {
                let reply = try document.engine.evaluate("2,0uiSmoot->m", reset: true,
                    settings: Preferences.shared.settings, units: Preferences.shared.units)
                check(reply.ok && reply.transcript.contains("3,4036m"), "persisted unit calculates in a new process")
            } catch { check(false, "persisted unit evaluation: \(error)") }
            finish()
        }

        do {
            Preferences.shared.settings.language = "de"
            Preferences.shared.settings.appearance = "modern"
            Preferences.shared.settings.overview = false
            try Preferences.shared.save()
            await settle()
            check(!document.modified, "a new native document is unmodified")
            check(document.modern.input.isEditable, "modern formula input is editable")
            await type("9007199254740993-9007199254740992", into: document.modern.input)
            key(36, modifiers: [], into: document.modern.input)
            await waitForCalculation(document)
            check(document.transcript.contains("=1\n"), "native UI preserves the 64-bit significand result")
            check(document.modern.input.string.isEmpty, "Return clears the submitted draft")
            let firstCalculation = document.currentDocument
            document.undo(); await settle()
            check(document.transcript.isEmpty && document.modern.input.string == "9007199254740993-9007199254740992",
                  "Modern calculation undo restores its source draft")
            document.redo(); await settle()
            check(document.currentDocument == firstCalculation && document.modern.input.string.isEmpty,
                  "Modern calculation redo restores the result")
            await type("strecke=120km\ndauer=1,5h\nstrecke/dauer->km/h", into: document.modern.input)
            key(36, modifiers: [], into: document.modern.input)
            await waitForCalculation(document)
            check(document.transcript.contains("80km/h"), "native UI calculates stateful multiline units")
            try await checkRecalculationState(returningTo: document)
            try await checkOverviewToggle(document)
            try await checkLatexIntegration(document)
            let latex = await NativeLatexChecks.run(directory: directory)
            checks += latex.checks
            failures += latex.failures.count
            for failure in latex.failures { print("FAIL: \(failure)") }
            print("LaTeX UI: \(latex.checks) checks, \(latex.failures.count) failures")
            try await NativePlotChecks.run(check: check, capture: capture, directory: directory)
            if ProcessInfo.processInfo.environment["PHYX_NATIVE_QA_FOCUS"] == "extensions" { finish() }

            if ProcessInfo.processInfo.environment["PHYX_NATIVE_QA_FOCUS"] == "overview" {
                NSApp.activate(ignoringOtherApps: true)
                window.makeKeyAndOrderFront(nil)
                for language in ["de", "en"] {
                    Preferences.shared.settings.language = language
                    Preferences.shared.settings.overview = true
                    try Preferences.shared.save()
                    document.updatePresentation()
                    for dark in [false, true] {
                        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                        document.updateEditorAppearance()
                        for width in [640, 1120] {
                            window.setContentSize(NSSize(width: width, height: 760))
                            await settle()
                            let name = "overview-\(language)-\(dark ? "dark" : "light")-\(width)"
                            checkBottomInput(document, name: name)
                            auditControls(window.contentView!, name: name)
                            for table in descendants(window.contentView!).compactMap({ $0 as? NSTableView }) {
                                guard !table.isHiddenOrHasHiddenAncestor else { continue }
                                let width = table.enclosingScrollView?.contentView.bounds.width ?? 0
                                check(table.numberOfColumns == 3, "\(name): all three catalog columns exist")
                                check(table.rect(ofColumn: table.numberOfColumns - 1).maxX <= width + 1,
                                      "\(name): unit column fits the visible sidebar")
                            }
                            if let frame = window.contentView?.superview { capture(frame, name: name + "-window") }
                        }
                    }
                }
                Preferences.shared.settings.language = "de"
                try Preferences.shared.save()
                let beforePlot = Set(NSApp.windows.map(ObjectIdentifier.init))
                document.plot()
                await settle()
                let builder = NSApp.windows.first { !beforePlot.contains(ObjectIdentifier($0)) && $0.title == "Diagramm erstellen" }
                check(builder != nil, "plot action opens the creation form without an existing dataset")
                if let builder, let form = builder.contentView {
                    let create = descendants(form).compactMap { $0 as? NSButton }.first { $0.title == "Erstellen" }
                    check(create != nil, "plot form exposes the native create action")
                    create?.performClick(nil)
                    await waitForCalculation(document)
                    let plot = NSApp.windows.flatMap { $0.contentView.map(descendants) ?? [] }.compactMap { $0 as? NativePlotView }.first
                    check(plot != nil, "native plot window opens after creating a dataset")
                    if let plot {
                        let points = plot.dataset["points"] as? [[String: Any]] ?? []
                        check(points.count > 10, "plot contains calculated samples")
                        check(document.transcript.contains("data([sin(x)];x;0;10)"), "plot creation appends its reproducible source to the document")
                        for dark in [false, true] {
                            plot.window?.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                            plot.window?.makeKeyAndOrderFront(nil)
                            await settle()
                            if let content = plot.window?.contentView {
                                auditControls(content, name: "plot-\(dark ? "dark" : "light")")
                                capture(content, name: "plot-\(dark ? "dark" : "light")")
                            }
                        }
                        let pdf = plot.dataWithPDF(inside: plot.bounds)
                        try pdf.write(to: directory.appendingPathComponent("native-plot.pdf"))
                        let parsed = CGPDFDocument(CGDataProvider(data: pdf as CFData)!)
                        check(pdf.count > 1000 && parsed?.numberOfPages == 1, "native plot export is a nonempty one-page PDF")
                        plot.window?.close()
                    }
                }
                finish()
            }

            for language in ProcessInfo.processInfo.environment["PHYX_NATIVE_QA_SKIP_LAYOUT"] == "1" ? [] : ["de", "en"] {
                Preferences.shared.settings.language = language
                try Preferences.shared.save()
                for dark in [false, true] {
                    let mode = dark ? "dark" : "light"
                    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                    document.updateEditorAppearance()
                    for overview in [false, true] {
                        Preferences.shared.settings.overview = overview
                        document.updatePresentation()
                        for width in [640, 900, 1120, 1600] {
                            window.setContentSize(NSSize(width: width, height: 760))
                            await settle()
                            let name = "modern-\(language)-\(mode)-\(width)\(overview ? "-overview" : "")"
                            checkBottomInput(document, name: name)
                            auditControls(window.contentView!, name: name)
                            capture(window.contentView!, name: name)
                            if width == 1120 && language == "de", let frame = window.contentView?.superview {
                                capture(frame, name: name + "-window")
                            }
                        }
                    }
                    for panel in ["settings", "units", "credits", "plot-builder"] {
                        let before = Set(NSApp.windows.map(ObjectIdentifier.init))
                        switch panel {
                        case "settings": NativePanels.shared.showSettings(parent: window)
                        case "units": NativePanels.shared.showUnits(parent: window)
                        case "plot-builder": NativePlotBuilder.show(parent: nil, onCreate: { _ in })
                        default: NativePanels.shared.showCredits()
                        }
                        await settle()
                        for child in NSApp.windows where !before.contains(ObjectIdentifier(child)) && child.isVisible {
                            child.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                            await settle()
                            if let view = child.contentView {
                                auditControls(view, name: "\(panel)-\(language)-\(mode)")
                                capture(view, name: "\(panel)-\(language)-\(mode)")
                                if panel == "plot-builder" {
                                    child.setContentSize(NSSize(width: 480, height: 420))
                                    if let expression = descendants(view).first(where: { $0.identifier?.rawValue == "plot-0" }) as? NSTextField {
                                        expression.stringValue = String(repeating: "sin(x)+cos(x)+", count: 6) + "x"
                                        NotificationCenter.default.post(name: NSControl.textDidChangeNotification, object: expression)
                                    }
                                    if let distribution = descendants(view).compactMap({ $0 as? NSSegmentedControl }).first {
                                        distribution.selectedSegment = 1
                                        if let action = distribution.action { NSApp.sendAction(action, to: distribution.target, from: distribution) }
                                    }
                                    await settle()
                                    check(descendants(view).compactMap { $0 as? NSTextField }.contains { $0.stringValue == L("Schritte", "Steps") }, "plot builder logarithmic step caption")
                                    auditControls(view, name: "\(panel)-\(language)-\(mode)-narrow")
                                    capture(view, name: "\(panel)-\(language)-\(mode)-narrow")
                                }
                            }
                            child.close()
                        }
                    }
                }
            }

            Preferences.shared.settings.language = "de"
            Preferences.shared.settings.overview = false
            try Preferences.shared.save()
            window.setContentSize(NSSize(width: 1120, height: 800))
            document.present()
            let draft = "radius=2,5m\npi*radius^2"
            await type(draft, into: document.modern.input)
            let entireDocument = document.currentDocument
            app.classicMode(nil); await settle()
            check(document.isClassic && document.classic.text == entireDocument, "Classic receives complete source and unfinished draft")
            check(document.currentDocument == entireDocument, "switching to Classic preserves the document")
            app.modernMode(nil); await settle()
            check(!document.isClassic && document.currentDocument == entireDocument, "switching to Modern preserves the document")
            check(document.modern.input.string == draft, "switching back to Modern restores the unfinished draft")

            app.classicMode(nil); await settle()
            let classicSource = "// Geschwindigkeit\nstrecke=120km\ndauer=1,5h\nstrecke/dauer->km/h\n=80km/h\n1/0\n=> Fehler an Position 0–3: Division durch null\n"
            await type(classicSource, into: document.classic.textView)
            for dark in [false, true] {
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                document.updateEditorAppearance(); await settle()
                check(document.classic.text == classicSource, "Classic appearance does not alter source")
                check(window.toolbar == nil, "Classic retains the uncluttered editor")
                capture(window.contentView!, name: "classic-\(dark ? "dark" : "light")")
            }
            await type("1+2\n=3\n", into: document.classic.textView)
            document.classic.selectedRange = NSRange(location: 5, length: 0)
            key(36, modifiers: [], into: document.classic.textView)
            await waitForCalculation(document)
            check(document.currentDocument.contains("=3"), "Return on a generated result preserves it")
            await type("/*\n1/0\n*/\n2+3\n", into: document.classic.textView)
            document.classic.selectedRange = NSRange(location: 4, length: 0)
            key(36, modifiers: [.control], into: document.classic.textView)
            await waitForCalculation(document)
            check(!document.currentDocument.contains("=>"), "Classic current-line calculation respects preceding block-comment context")
            await type("// 😀 µ Ω\n2+3\n", into: document.classic.textView)
            let source = document.currentDocument as NSString
            let line = source.range(of: "2+3")
            document.classic.selectedRange = NSRange(location: line.location + 1, length: 0)
            key(36, modifiers: [], into: document.classic.textView)
            await waitForCalculation(document)
            check(document.currentDocument.contains("=5"), "Classic Return addresses source by UTF-16 offset")
            document.classic.textView.undoManager?.undo(); await settle()
            if document.currentDocument != source as String {
                print("UNDO EXPECTED \(String(reflecting: source as String)) ACTUAL \(String(reflecting: document.currentDocument)) EDITOR \(String(reflecting: document.classic.text))")
            }
            check(document.currentDocument == source as String, "Classic calculation undo restores the document model")
            document.classic.textView.undoManager?.redo(); await settle()
            check(document.currentDocument.contains("=5"), "Classic calculation redo restores the result")

            let file = directory.appendingPathComponent("native-ui-document.txt")
            let fileText = "laenge=2,5m\nlaenge->cm\n=250cm\n"
            try fileText.write(to: file, atomically: true, encoding: .utf8)
            try document.open(file); await waitForCalculation(document)
            check(!document.modified && document.currentDocument == fileText, "opening a document preserves its saved text")
            await type("laenge=3,5m\nlaenge->cm\n", into: document.classic.textView)
            document.recalculate(); await waitForCalculation(document)
            check(document.save(), "native document saves without conversion")
            check(try String(contentsOf: file, encoding: .utf8) == document.currentDocument, "saved UTF-8 document is exact")

            let unit = UserUnit(name: "UI Smoot", symbol: "uiSmoot", definition: "1,7018m")
            var units = Preferences.shared.units.filter { $0.symbol != unit.symbol }
            units.append(unit)
            try CalculationEngine().validate(units)
            try Preferences.shared.saveUnits(units)
            let reloaded = Preferences()
            check(reloaded.units.contains(unit), "custom unit survives preferences reload")
            Preferences.shared.settings.appearance = "classic"; try Preferences.shared.save()
            await restartCheck(phase: "classic")
            Preferences.shared.settings.appearance = "modern"; try Preferences.shared.save()
            await restartCheck(phase: "modern")
        } catch { check(false, "native UI check error: \(error)") }
        finish()
    }

    private static func check(_ condition: Bool, _ message: String) {
        checks += 1
        if !condition { failures += 1 }
        print("\(condition ? "PASS" : "FAIL"): \(message)")
        fflush(stdout)
    }
    private static func settle() async {
        try? await Task.sleep(nanoseconds: 150_000_000)
        for window in NSApp.windows where window.isVisible {
            window.contentView?.layoutSubtreeIfNeeded(); window.displayIfNeeded()
        }
    }
    private static func waitForCalculation(_ document: DocumentWindow) async {
        let deadline = Date(timeIntervalSinceNow: 30)
        while document.busy && Date() < deadline { try? await Task.sleep(nanoseconds: 10_000_000) }
        check(!document.busy, "calculation completes")
        await settle()
    }
    private static func checkRecalculationState(returningTo original: DocumentWindow) async throws {
        let savedAppearance = Preferences.shared.settings.appearance
        let document = try DocumentWindow(createDocument: true)
        defer {
            document.setModified(false)
            document.window?.close()
            Preferences.shared.settings.appearance = savedAppearance
            try? Preferences.shared.save()
            original.present()
        }
        Preferences.shared.settings.appearance = "modern"
        try Preferences.shared.save()
        document.updatePresentation()
        document.present()
        await type("kept=7", into: document.modern.input)
        key(36, modifiers: [], into: document.modern.input)
        await waitForCalculation(document)
        check(document.reservedSymbols.contains("kept"), "Modern calculation defines a persistent variable")
        Preferences.shared.settings.appearance = "classic"
        try Preferences.shared.save()
        document.updatePresentation()
        await type("kept+1", into: document.classic.textView)
        document.recalculate()
        await waitForCalculation(document)
        check(document.currentDocument.contains("=8\n") && !document.currentDocument.contains("=>"),
              "Recalculate All preserves variables whose defining source was removed")
        check(document.reservedSymbols.contains("kept"), "Recalculate All retains the existing calculator state")
    }
    private static func type(_ text: String, into editor: NSTextView) async {
        editor.window?.makeFirstResponder(editor)
        editor.insertText(text, replacementRange: NSRange(location: 0, length: (editor.string as NSString).length))
        await settle()
    }
    private static func checkOverviewToggle(_ document: DocumentWindow) async throws {
        guard let window = document.window, let split = window.contentView as? NSSplitView else {
            check(false, "overview uses a native split view"); return
        }
        let previous = Preferences.shared.settings
        let originalText = document.currentDocument
        let oldSize = split.bounds.size
        defer {
            Preferences.shared.settings = previous
            try? Preferences.shared.save()
            window.setContentSize(oldSize)
        }
        for appearance in ["modern", "classic"] {
            Preferences.shared.settings.appearance = appearance
            for dark in [false, true] {
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                for width in [640, 1120] {
                    Preferences.shared.settings.overview = true
                    try Preferences.shared.save()
                    window.setContentSize(NSSize(width: width, height: 760))
                    await settle()
                    let size = split.bounds.size
                    for cycle in 1...3 {
                        let name = "sidebar-\(appearance)-\(dark ? "dark" : "light")-\(width)-\(cycle)"
                        document.toggleOverview()
                        await settle()
                        check(split.arrangedSubviews.count == 1 && document.catalog.superview == nil,
                              "\(name): hiding removes the pane and divider immediately")
                        let frame = split.arrangedSubviews.first?.frame ?? .zero
                        check(abs(frame.width - split.bounds.width) < 1 && abs(frame.minX) < 1,
                              "\(name): editor fills the whole window without a resize")
                        check(split.bounds.size == size, "\(name): hide does not resize the window")
                        if cycle == 3 {
                            capture(split, name: "\(name)-hidden")
                            if appearance == "modern" { checkBottomInput(document, name: name) }
                        }
                        document.toggleOverview()
                        await settle()
                        check(split.arrangedSubviews.count == 2 && document.catalog.superview === split && document.catalog.frame.width >= 280,
                              "\(name): overview returns without an empty placeholder")
                        check(document.currentDocument == originalText, "\(name): toggling preserves the document")
                    }
                }
            }
        }
    }
    private static func checkLatexIntegration(_ document: DocumentWindow) async throws {
        let text = document.currentDocument
        let before = try JSONSerialization.data(withJSONObject: document.engine.request(["op": "snapshot"]).data, options: [.sortedKeys])
        let windows = Set(NSApp.windows.map(ObjectIdentifier.init))
        document.present()
        document.exportLatex()
        await settle()
        let export = NSApp.windows.first { !windows.contains(ObjectIdentifier($0)) && $0.windowController is NativeLatexExport }
        check(export != nil, "document action opens the native LaTeX export")
        if let controller = export?.windowController as? NativeLatexExport {
            check(controller.codeView.string.contains("80km"), "LaTeX export contains the current document's existing result")
            controller.dismiss()
        }
        let after = try JSONSerialization.data(withJSONObject: document.engine.request(["op": "snapshot"]).data, options: [.sortedKeys])
        check(before == after && text == document.currentDocument, "LaTeX export preserves the exact calculator state and document")
    }
    private static func key(_ code: UInt16, modifiers: NSEvent.ModifierFlags, into editor: NSTextView) {
        if let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: editor.window?.windowNumber ?? 0,
            context: nil, characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: code) {
            editor.keyDown(with: event)
        }
    }
    private static func descendants(_ view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap { descendants($0) }
    }
    private static func checkBottomInput(_ document: DocumentWindow, name: String) {
        let workspace = document.modern
        let glasses = descendants(workspace).compactMap { $0 as? NSGlassEffectView }
        check(glasses.count == 1, "\(name): real native Liquid Glass composer")
        guard let glass = glasses.first else { return }
        let rect = workspace.convert(glass.bounds, from: glass)
        check(abs(rect.minY - workspace.bounds.minY - 18) < 2, "\(name): input anchored at bottom")
        check(rect.width > 0 && abs(rect.width - workspace.bounds.width + 36) < 2, "\(name): input follows available width")
        check((document.modern.input.enclosingScrollView?.bounds.height ?? 999) <= 130, "\(name): input remains compact")
    }
    private static func auditControls(_ root: NSView, name: String) {
        let controls = descendants(root).filter { view in
            guard !view.isHiddenOrHasHiddenAncestor, !view.visibleRect.isEmpty else { return false }
            if view is NSButton || view is NSSegmentedControl { return true }
            if let text = view as? NSTextField { return text.isEditable }
            if let text = view as? NSTextView { return text.isEditable }
            return false
        }
        var overlaps = 0
        for (index, a) in controls.enumerated() {
            for b in controls.dropFirst(index + 1) {
                if a.isDescendant(of: b) || b.isDescendant(of: a) { continue }
                let aVisible = a.bounds.intersection(a.visibleRect)
                let bVisible = b.bounds.intersection(b.visibleRect)
                let rect = root.convert(aVisible, from: a).intersection(root.convert(bVisible, from: b))
                if rect.width > 2 && rect.height > 2 {
                    overlaps += 1
                    print("OVERLAP \(name): \(Swift.type(of: a)) / \(Swift.type(of: b)) \(rect)")
                }
            }
        }
        check(overlaps == 0, "\(name): \(controls.count) visible controls, no overlaps")
    }
    private static func capture(_ view: NSView, name: String) {
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            check(false, "\(name): screenshot allocation"); return
        }
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            view.cacheDisplay(in: view.bounds, to: bitmap)
        }
        do {
            // AppKit's cache omits the window-server background for transparent
            // content views. Composite that exact native window colour before
            // inspecting the capture, keeping all control pixels unchanged.
            guard let composed = NSBitmapImageRep(bitmapDataPlanes: nil,
                pixelsWide: bitmap.pixelsWide, pixelsHigh: bitmap.pixelsHigh,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
                let context = NSGraphicsContext(bitmapImageRep: composed), let source = bitmap.cgImage
            else { throw NativeError.invalidResponse }
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = context
            view.effectiveAppearance.performAsCurrentDrawingAppearance {
                (view.window?.backgroundColor ?? NSColor.windowBackgroundColor).setFill()
                NSRect(x: 0, y: 0, width: bitmap.pixelsWide, height: bitmap.pixelsHigh).fill()
            }
            context.cgContext.draw(source, in: CGRect(x: 0, y: 0, width: bitmap.pixelsWide, height: bitmap.pixelsHigh))
            NSGraphicsContext.restoreGraphicsState()
            guard let bytes = composed.representation(using: .png, properties: [:]) else { throw NativeError.invalidResponse }
            try bytes.write(to: directory.appendingPathComponent(name + ".png"))
        } catch { check(false, "\(name): screenshot \(error)") }
    }
    private static func restartCheck(phase: String) async {
        guard let executable = Bundle.main.executableURL else { check(false, "restart executable missing"); return }
        let process = Process(); process.executableURL = executable
        process.arguments = ["--ui-check"]
        var environment = ProcessInfo.processInfo.environment
        environment["PHYX_NATIVE_QA_PHASE"] = phase; process.environment = environment
        let output = Pipe(); process.standardOutput = output; process.standardError = output
        do {
            try process.run()
            let deadline = Date(timeIntervalSinceNow: 30)
            while process.isRunning && Date() < deadline { try? await Task.sleep(nanoseconds: 50_000_000) }
            if process.isRunning { process.terminate(); check(false, "\(phase) restart timed out"); return }
            let data = output.fileHandleForReading.readDataToEndOfFile()
            print(String(decoding: data, as: UTF8.self))
            check(process.terminationStatus == 0, "\(phase) and own units survive a full app restart")
        } catch { check(false, "\(phase) restart: \(error)") }
    }
    private static func finish() -> Never {
        print("Native UI: \(checks) checks, \(failures) failures")
        fflush(stdout)
        exit(failures == 0 ? 0 : 1)
    }
}
