import SwiftUI
import Foundation
#if canImport(UIKit)
import UIKit

/// Runs only with an explicit QA flag and isolated data directory. The rendered
/// images are UIKit/Mac-Catalyst previews, not iPhone simulator screenshots.
@MainActor
enum NeoMobileUICheck {
    private static var started = false
    private static var checks = 0
    private static var failures = 0
    private static func check(_ value: Bool, _ message: String) {
        checks += 1; if !value { failures += 1 }
        print("\(value ? "PASS" : "FAIL"): \(message)"); fflush(stdout)
    }
    // Root-controller replacement cancels the initial SwiftUI .task. Use a
    // continuation so snapshots still wait for UIKit transitions to finish.
    private static func settle() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { continuation.resume() }
        }
    }
    private static func descendants(_ view: UIView) -> [UIView] { [view] + view.subviews.flatMap(descendants) }
    private static func wait(_ store: NeoStore) async {
        let deadline = Date(timeIntervalSinceNow: 40)
        await settle()
        while store.busy && Date() < deadline { await settle() }
        check(!store.busy, "calculation completes")
    }

    static func run(_ store: NeoStore) async {
        guard !started else { return }; started = true
        guard let isolated = ProcessInfo.processInfo.environment["PHYX_NEO_DATA_DIR"], !isolated.isEmpty,
              let folder = ProcessInfo.processInfo.environment["PHYX_NEO_QA_DIR"], !folder.isEmpty else {
            fputs("UI checks require isolated PHYX_NEO_DATA_DIR and PHYX_NEO_QA_DIR.\n", stderr); exit(2)
        }
        let directory = URL(fileURLWithPath: folder, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            await store.waitUntilReady(); await settle()
            guard let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).flatMap(\.windows).first(where: \.isKeyWindow) else {
                check(false, "UIKit key window exists"); finish()
            }
            var settings = store.settings; settings.language = "de"; settings.appearance = "modern"; settings.overview = false
            store.updateSettings(settings)
            await render(NeoMainView(store: store), in: window, size: CGSize(width: 390, height: 844), dark: false, name: nil, directory: directory)
            if let editor = descendants(window.rootViewController!.view).compactMap({ $0 as? NeoUIKitTextView }).first {
                editor.becomeFirstResponder()
                editor.insertText("9007199254740993-9007199254740992")
                await settle()
                check(store.draft == "9007199254740993-9007199254740992", "UIKit input preserves integers beyond Double precision")
                editor.calculateAndAdvance(); await wait(store)
                check(store.transcript.contains("=1\n"), "UIKit calculate action uses unchanged Extended core")
                editor.resignFirstResponder()
            } else { check(false, "modern native UIKit editor exists") }
            store.draft = "strecke=120km\ndauer=1,5h\nstrecke/dauer->km/h"
            await store.calculateAsync()
            check(store.transcript.contains("80km/h"), "mobile store calculates stateful units exactly")
            let original = store.fullText
            for language in ["de", "en"] {
                settings = store.settings; settings.language = language; settings.appearance = "modern"
                store.updateSettings(settings)
                for dark in [false, true] {
                    for size in [CGSize(width: 390, height: 844), CGSize(width: 844, height: 390), CGSize(width: 768, height: 1024), CGSize(width: 1024, height: 768)] {
                        for overview in [false, true] {
                            settings = store.settings; settings.overview = overview; store.updateSettings(settings)
                            let name = "universal-\(language)-\(dark ? "dark" : "light")-\(Int(size.width))-\(Int(size.height))-\(overview ? "overview" : "full")"
                            await render(NeoMainView(store: store), in: window, size: size, dark: dark, name: name, directory: directory)
                            let root = window.rootViewController!.view!
                            let editors = descendants(root).compactMap { $0 as? NeoUIKitTextView }
                            check(editors.count == 1, "\(name): one native formula editor")
                            if let editor = editors.first {
                                let frame = editor.convert(editor.bounds, to: root)
                                check(frame.height <= 110 && frame.height >= 44, "\(name): formula input remains compact")
                                check(frame.maxY <= root.bounds.maxY && frame.minY > root.bounds.height * 0.4, "\(name): input stays in lower window area")
                                if !overview || size.width < 780 {
                                    check(frame.width > root.bounds.width - 100, "\(name): no reserved empty sidebar space")
                                } else { check(frame.width < root.bounds.width - 250, "\(name): tablet overview has its own space") }
                                check(editor.autocorrectionType == .no && editor.smartQuotesType == .no && editor.smartDashesType == .no,
                                      "\(name): keyboard preserves calculator syntax")
                            }
                        }
                    }
                    settings = store.settings; settings.overview = false; store.updateSettings(settings); store.setAppearance("classic")
                    await render(NeoMainView(store: store), in: window, size: CGSize(width: 390, height: 844), dark: dark,
                                 name: "classic-\(language)-\(dark ? "dark" : "light")", directory: directory)
                    if let editor = descendants(window.rootViewController!.view).compactMap({ $0 as? NeoUIKitTextView }).first {
                        check(editor.text == original, "Classic UIKit editor preserves the whole source")
                        check(editor.font?.familyName == "Arial", "Classic UIKit editor retains Arial")
                    } else { check(false, "Classic UIKit editor exists") }
                    store.setAppearance("modern")
                    await render(NeoSettingsView(store: store), in: window, size: CGSize(width: 390, height: 844), dark: dark,
                                 name: "settings-\(language)-\(dark ? "dark" : "light")", directory: directory)
                    await render(NeoLatexView(text: original, variables: ["strecke", "dauer"], functions: ["sqrt"], language: language),
                                 in: window, size: CGSize(width: 390, height: 844), dark: dark,
                                 name: "latex-\(language)-\(dark ? "dark" : "light")", directory: directory)
                    await render(NeoUnitsView(store: store), in: window, size: CGSize(width: 390, height: 844), dark: dark,
                                 name: "units-\(language)-\(dark ? "dark" : "light")", directory: directory)
                }
            }
            store.draft = "unsubmitted=123"
            await store.calculateExpressionAsync("data([sin(x)];x;0;10)")
            check(store.draft == "unsubmitted=123", "dataset generation preserves the pending formula")
            check(!store.reply.catalog("datasets").isEmpty, "unchanged core produces the plot dataset")
            for dark in [false, true] {
                await render(NeoPlotView(datasets: store.reply.catalog("datasets"), language: "de", decimalSeparator: ","),
                             in: window, size: CGSize(width: 1024, height: 768), dark: dark,
                             name: "plot-tablet-\(dark ? "dark" : "light")", directory: directory)
                await render(NeoPlotView(datasets: store.reply.catalog("datasets"), language: "de", decimalSeparator: ","),
                             in: window, size: CGSize(width: 390, height: 844), dark: dark,
                             name: "plot-phone-\(dark ? "dark" : "light")", directory: directory)
            }
            let unit = NeoUnit(name: "Smoot", symbol: "qaSmoot", definition: "1,7018m")
            try await store.saveUnits([unit]); store.setAppearance("classic"); try store.persistNow()
            let reloaded = NeoStore(directory: store.directory); await reloaded.waitUntilReady()
            check(reloaded.settings.appearance == "classic" && reloaded.units == [unit] && reloaded.draft == store.draft,
                  "Classic, custom units and pending text survive a fresh store")
            check(store.transcript.hasPrefix(original),
                  "presentation changes preserve the prior calculation document")
            for url in try NeoPlotExport.writeSamples(to: directory) {
                let data = try Data(contentsOf: url)
                check(data.count > 500, "native mobile \(url.pathExtension) export is nonempty")
                if url.pathExtension == "pdf" {
                    let pdf = CGPDFDocument(CGDataProvider(data: data as CFData)!)
                    check(pdf?.numberOfPages == 1, "mobile PDF export is a valid single page")
                } else if url.pathExtension == "png" {
                    check(UIImage(data: data) != nil, "mobile PNG export is decodable")
                } else if url.pathExtension == "svg" {
                    check(XMLParser(data: data).parse(), "mobile SVG export is well-formed")
                }
            }
            try store.exportUTF8().write(to: directory.appendingPathComponent("mobile-document.txt"))
        } catch { check(false, "UI check error: \(error)") }
        finish()
    }

    private static func render<V: View>(_ content: V, in window: UIWindow, size: CGSize, dark: Bool, name: String?, directory: URL) async {
        window.rootViewController = nil
        #if targetEnvironment(macCatalyst)
        if let restrictions = window.windowScene?.sizeRestrictions {
            restrictions.minimumSize = CGSize(width: 320, height: 320)
            restrictions.maximumSize = CGSize(width: 1600, height: 1600)
        }
        #endif
        window.frame = CGRect(origin: window.frame.origin, size: size)
        let host = UIHostingController(rootView: content.environment(\.colorScheme, dark ? .dark : .light))
        host.overrideUserInterfaceStyle = dark ? .dark : .light
        host.view.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host; window.makeKeyAndVisible()
        host.view.setNeedsLayout(); host.view.layoutIfNeeded(); await settle()
        if let name {
            let bounds = host.view.bounds
            check(abs(bounds.width - size.width) < 2 && abs(bounds.height - size.height) < 2, "\(name): requested UIKit viewport size")
            let format = UIGraphicsImageRendererFormat(); format.scale = 2; format.opaque = true
            let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { _ in
                UIColor.systemBackground.setFill(); UIRectFill(bounds)
                host.view.drawHierarchy(in: bounds, afterScreenUpdates: true)
            }
            do { try image.pngData()!.write(to: directory.appendingPathComponent(name + ".png")) }
            catch { check(false, "\(name): capture failed") }
        }
    }
    private static func finish() -> Never {
        print("Universal UIKit preview: \(checks) checks, \(failures) failures. Mac Catalyst; no iOS simulator/device claim.")
        fflush(stdout); exit(failures == 0 ? 0 : 1)
    }
}
#endif
