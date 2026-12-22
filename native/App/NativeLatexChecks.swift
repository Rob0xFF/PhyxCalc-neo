import AppKit

/// Called only by the explicit isolated native UI check. The named pasteboard
/// keeps the user's clipboard intact, and all files go to the caller's QA dir.
@MainActor
@available(macOS 26.0, *)
enum NativeLatexChecks {
    struct Result {
        var checks = 0
        var failures: [String] = []
    }

    static func run(directory: URL) async -> Result {
        var result = Result()
        func check(_ condition: Bool, _ text: String) {
            result.checks += 1
            if !condition { result.failures.append(text) }
            print("\(condition ? "PASS" : "FAIL"): LaTeX \(text)")
        }
        let oldLanguage = Preferences.shared.settings.language
        defer { Preferences.shared.settings.language = oldLanguage }
        let sample = "v0=2,5m\nv0->cm\n=250cm\nsqrt(4)+root3(8)\n=4\nα+Ω\n// 50% & UTF-8"
        let pasteboard = NSPasteboard(name: .init("PhyxCalcNeo-LaTeX-QA-" + UUID().uuidString))
        defer { pasteboard.releaseGlobally() }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for language in ["de", "en"] {
                Preferences.shared.settings.language = language
                let controller = NativeLatexExport.show(parent: nil, text: sample, variables: ["v0"], functions: ["sqrt", "root"])
                guard let window = controller.window, let content = window.contentView else {
                    check(false, "window exists"); continue
                }
                check(controller.codeView.string.contains("v_{0}=250cm"), "original conversion/result formatting")
                check(!controller.codeView.isAutomaticQuoteSubstitutionEnabled && !controller.codeView.isAutomaticDashSubstitutionEnabled,
                      "editor preserves literal LaTeX syntax")
                controller.codeView.insertText("\n% edited α", replacementRange: NSRange(location: (controller.codeView.string as NSString).length, length: 0))
                let edited = controller.codeView.string
                controller.copyCode(to: pasteboard)
                check(pasteboard.string(forType: .string) == edited, "clipboard uses the edited preview exactly")
                let path = directory.appendingPathComponent("latex-\(language).tex")
                try controller.writeCode(to: path)
                check(try String(contentsOf: path, encoding: .utf8) == edited, "UTF-8 file equals the edited preview")
                controller.documentToggle.performClick(nil)
                check(controller.codeView.string.contains("\\usepackage{fontspec}") && controller.codeView.string.contains("% edited α"),
                      "full document preserves edits and supports Unicode")
                controller.documentToggle.performClick(nil)
                check(controller.codeView.string == edited, "document/fragment switch preserves the edited snippet")
                for dark in [false, true] {
                    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                    for width in [520, 820] {
                        window.setContentSize(NSSize(width: width, height: 420))
                        try? await Task.sleep(nanoseconds: 120_000_000)
                        content.layoutSubtreeIfNeeded(); window.displayIfNeeded()
                        let name = "latex-\(language)-\(dark ? "dark" : "light")-\(width)"
                        let controls = descendants(content).filter { ($0 is NSButton || $0 is NSTextView) && !$0.isHiddenOrHasHiddenAncestor }
                        var overlap = false
                        for (i, a) in controls.enumerated() {
                            for b in controls.dropFirst(i + 1) where !a.isDescendant(of: b) && !b.isDescendant(of: a) {
                                let intersection = content.convert(a.bounds.intersection(a.visibleRect), from: a)
                                    .intersection(content.convert(b.bounds.intersection(b.visibleRect), from: b))
                                if intersection.width > 2 && intersection.height > 2 { overlap = true }
                            }
                        }
                        check(!overlap, "\(name) controls do not overlap")
                        check(controller.codeView.enclosingScrollView!.bounds.height >= 190, "\(name) preview remains readable")
                        try capture(content, to: directory.appendingPathComponent(name + ".png"))
                    }
                }
                controller.dismiss()
            }
        } catch { check(false, "UI/export error: \(error)") }
        return result
    }

    private static func descendants(_ view: NSView) -> [NSView] { [view] + view.subviews.flatMap(descendants) }

    private static func capture(_ view: NSView, to url: URL) throws {
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { throw NativeError.invalidResponse }
        view.effectiveAppearance.performAsCurrentDrawingAppearance { view.cacheDisplay(in: view.bounds, to: bitmap) }
        guard let data = bitmap.representation(using: .png, properties: [:]) else { throw NativeError.invalidResponse }
        try data.write(to: url)
    }
}
