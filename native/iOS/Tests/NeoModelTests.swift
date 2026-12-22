import Foundation
#if !NEO_HOST_TEST
import XCTest
@testable import PhyxCalcNeoMobile
#endif

@MainActor
enum NeoSharedChecks {
    static func run(directory: URL, check: (Bool, String) -> Void) async throws {
        let partial = try JSONDecoder().decode(NeoSettings.self, from: Data("{\"language\":\"en\",\"appearance\":\"classic\",\"precision\":21}".utf8))
        check(partial.language == "en" && partial.appearance == "classic" && partial.precision == 21, "existing settings survive decoding")
        check(partial.decimalSeparator == "auto" && partial.imaginaryUnit == "i" && partial.unitMode == 1, "missing settings migrate to established defaults")
        let invalid = try JSONDecoder().decode(NeoSettings.self, from: Data("{\"language\":\"xx\",\"precision\":0,\"format\":\"bad\",\"classicFontSize\":-8}".utf8))
        check(invalid == NeoSettings(), "invalid settings normalize without discarding other valid settings")
        check(try JSONDecoder().decode(NeoSettings.self, from: JSONEncoder().encode(partial)) == partial, "settings Codable round trip")

        let engine = try NeoEngine()
        let exact = try await engine.request(["op": "record", "text": "9007199254740993-9007199254740992"])
        check(exact.data["real"] as? String == "1", "64-bit-significand calculation remains a string")
        let syntax = try await engine.evaluate("a=2;b=3;ab=5;ab\n3a²\n10°C-5°C->K\n1 2\n2|-3|", reset: true, settings: NeoSettings(), units: [])
        check(syntax.events.compactMap { $0["text"] as? String } == ["=5", "=12", "=5K", "=2", "=6"], "Delphi syntax and temperature offsets")
        let fraction = try await engine.request(["op": "record", "text": "0,125"])
        check(fraction.data["fraction"] as? String == "1/8", "continued fraction display")
        let tokens = try await engine.evaluate("f(x)=1 2+x\nf(1)\nmax(1,3 ,2)\nsqrt(4m²)", reset: true, settings: NeoSettings(), units: [])
        check(tokens.events.compactMap { $0["text"] as? String } == ["=3", "=2", "=2m"], "function whitespace, comma ambiguity and unit binding")
        let arc = try await engine.request(["op": "record", "text": "arcsin(9/100)"])
        check((arc.data["imag"] as? String).map { $0 == "0" || $0 == "-0" } == true, "real inverse sine stays real")
        let huge = try await engine.request(["op": "record", "text": "1e400"])
        check(huge.ok && huge.data["real"] is String, "values outside binary64 stay exact string values")
        _ = try await engine.evaluate("saved=7\n3", reset: true, settings: NeoSettings(), units: [])
        let retained = try await engine.evaluate("saved+#", settings: NeoSettings(), units: [])
        check(retained.events.first?["text"] as? String == "=10", "evaluate reset:false preserves variables and last result")
        let other = try NeoEngine()
        let independent = try await other.evaluate("saved", settings: NeoSettings(), units: [])
        check(!independent.ok, "independent document engines do not share variables")
        let dataset = try await engine.evaluate("data([x^2];x;0;2;1)", settings: NeoSettings(), units: [])
        let points = dataset.catalog("datasets").first?["points"] as? [[String: Any]] ?? []
        check(points.compactMap { $0["y"] as? String } == ["0", "1", "4"], "dataset coordinates are strings with original values")
        let reset = try await engine.evaluate("saved", reset: true, settings: NeoSettings(), units: [])
        check(!reset.ok && reset.catalog("datasets").isEmpty, "new session discards variables and datasets")

        let store = NeoStore(directory: directory.appendingPathComponent("session"))
        await store.waitUntilReady()
        check(!store.busy && store.error == nil, "store initializes a working document session")
        store.draft = "v=7"; await store.calculateAsync()
        store.draft = "3"; await store.calculateAsync()
        check(store.transcript == "v=7\n3\n=3\n" && store.draft.isEmpty, "input and output append once and clear submitted draft")
        store.setTranscript("v+#")
        await store.recalculateAsync()
        check(store.transcript == "v+#\n=10\n", "recalculate retains engine state after source editing")
        do {
            try await store.saveUnits([NeoUnit(name: "Collision", symbol: "v", definition: "1m")])
            check(false, "live-variable unit collision must fail")
        } catch {
            let persisted = try JSONDecoder().decode(NeoStore.SavedState.self, from: Data(contentsOf: store.directory.appendingPathComponent("state.json")))
            check(store.units.isEmpty && persisted.units.isEmpty, "failed live installation rolls back persistent unit preferences")
        }
        let smoot = NeoUnit(name: "Smoot", symbol: "smoot", definition: "1,7018m")
        try await store.saveUnits([smoot])
        store.draft = "untouched"
        await store.calculateExpressionAsync("v+#")
        check(store.transcript.hasSuffix("v+#\n=17\n") && store.draft == "untouched", "adding units and explicit expressions preserve live state and draft")
        await store.calculateExpressionAsync("2smoot->m")
        check(store.transcript.hasSuffix("2smoot->m\n=3.4036m\n"), "custom unit uses the unchanged engine conversion")
        let beforeInvalidUnits = store.units
        do {
            try await store.saveUnits([smoot, NeoUnit(name: "Bad", symbol: "m", definition: "3m")])
            check(false, "standard-unit collision is rejected")
        } catch { check(store.units == beforeInvalidUnits, "invalid unit batch preserves stored definitions") }
        try await store.saveUnits([NeoUnit(name: "Smoot", symbol: "smoot", definition: "2m")])
        await store.calculateExpressionAsync("2smoot->m")
        check(store.transcript.hasSuffix("2smoot->m\n=4m\n"), "edited custom definition takes effect in a reconstructed session")

        await store.newDocumentAsync()
        check(store.transcript.isEmpty && store.draft.isEmpty && store.reply.catalog("datasets").isEmpty, "new document clears transcript, draft and calculator datasets")
        store.draft = "temperature=2m"; await store.calculateAsync()
        store.draft = "9007199254740993-9007199254740992"; await store.calculateAsync()
        store.draft = "mustnotrun=99"
        let submitted = store.transcript
        store.setAppearance("classic")
        check(store.fullText == submitted + "mustnotrun=99", "classic displays existing transcript and unsubmitted draft once")
        store.setTranscript(store.fullText + "+1")
        store.setAppearance("modern")
        check(store.transcript == submitted && store.draft == "mustnotrun=99+1", "editing classic draft tail preserves draft when switching back")
        store.setAppearance("classic")
        var next = store.settings; next.language = "en"; next.decimalSeparator = "comma"; store.updateSettings(next)
        store.selection = NSRange(location: (store.fullText as NSString).length, length: 0)
        try store.persistNow()
        store.saveNow()
        let disk = try Data(contentsOf: store.directory.appendingPathComponent("state.json"))
        let saved = try JSONDecoder().decode(NeoStore.SavedState.self, from: disk)
        check(saved.document.transcript == submitted && saved.document.draft == "mustnotrun=99+1", "disk keeps exact input/output and draft separately")
        check(saved.settings.appearance == "classic" && saved.settings.language == "en" && saved.units.first?.definition == "2m", "mode, language and units persist together")

        let restarted = NeoStore(directory: store.directory)
        let visibleAtLoad = restarted.fullText
        await restarted.waitUntilReady()
        check(restarted.fullText == visibleAtLoad && restarted.transcript == submitted, "cold-start reconstruction does not rewrite saved results")
        check(restarted.draft == "mustnotrun=99+1", "cold start preserves unsent draft")
        let names = restarted.reply.catalog("variables").compactMap { $0["name"] as? String }
        check(names.contains("temperature") && !names.contains("mustnotrun"), "only submitted transcript rebuilds calculator state")
        await restarted.calculateExpressionAsync("temperature")
        check(restarted.reply.events.first?["text"] as? String == "=2m", "restored calculator resolves saved assignments")
        check(restarted.exportUTF8() == Data(restarted.fullText.utf8), "UTF-8 export includes unsubmitted draft exactly once")
        let prior = restarted.fullText
        do { try await restarted.importUTF8(Data([0xff, 0xfe]), name: "invalid"); check(false, "invalid UTF-8 rejected") }
        catch { check(restarted.fullText == prior, "failed import does not replace current document") }
        let imported = "β=2\nβ+3\n=5\n"
        try await restarted.importUTF8(Data(("\u{FEFF}" + imported).utf8), name: "Greek.txt")
        check(restarted.transcript == imported && restarted.title == "Greek.txt", "UTF-8 BOM import preserves visible Greek document")
        check(restarted.draft.isEmpty && !restarted.reply.catalog("variables").contains { $0["name"] as? String == "temperature" }, "import creates a fresh isolated session")
        restarted.setTranscript("β=2\nβ+4")
        restarted.selection = NSRange(location: 7, length: 0)
        await restarted.calculateLineAsync(NSRange(location: 4, length: 3), advance: false)
        check(restarted.transcript == "β=2\nβ+4\n=6", "classic current-line evaluation replaces only the requested line's output")
        check(restarted.selection.location == 7, "Ctrl-Return-style calculation preserves UTF-16 caret")
        check(restarted.cards.last?.output == "=6" && restarted.cards.last?.hasError == false, "cards expose exact result syntax")
        for separator in ["\r\n", "\r", "\u{2029}"] {
            let text = "1+2" + separator + "3+4"
            restarted.setTranscript(text)
            restarted.selection = NSRange(location: (text as NSString).length, length: 0)
            await restarted.calculateLineAsync(NSRange(location: ("1+2" + separator as NSString).length, length: 3), advance: false)
            check(restarted.transcript == "1+2\n3+4\n=7" && restarted.selection.location == 7,
                  "classic line and caret follow normalized document separators")
        }
        let emoji = "/* 😀 */ 1+2"
        restarted.setTranscript(emoji)
        restarted.selection = NSRange(location: (emoji as NSString).length, length: 0)
        await restarted.calculateLineAsync(NSRange(location: 0, length: (emoji as NSString).length), advance: false)
        check(restarted.transcript == emoji + "\n=3" && restarted.selection.location == (emoji as NSString).length,
              "UTF-16 caret remains correct after a non-BMP character")
        await restarted.newDocumentAsync()
        restarted.setTranscript("1+")
        restarted.selection = NSRange(location: 2, length: 0)
        await restarted.calculateLineAsync(NSRange(location: 0, length: 2))
        restarted.setTranscript(restarted.transcript + "2")
        restarted.selection = NSRange(location: (restarted.transcript as NSString).length, length: 0)
        await restarted.calculateLineAsync(NSRange(location: 3, length: 1))
        restarted.selection = NSRange(location: (restarted.transcript as NSString).length, length: 0)
        await restarted.calculateLineAsync(NSRange(location: (restarted.transcript as NSString).length, length: 0))
        check(restarted.transcript == "1+\n2\n=3\n", "classic list terminates only on an empty submitted line")
        let beforeInvalidRange = restarted.fullText
        await restarted.calculateLineAsync(NSRange(location: NSNotFound, length: 0))
        await restarted.calculateLineAsync(NSRange(location: 0, length: Int.max))
        check(restarted.fullText == beforeInvalidRange, "out-of-date editor ranges never change the document")

        let concurrent = try NeoEngine()
        let answers = try await withThrowingTaskGroup(of: String.self) { group in
            for index in 1...32 {
                group.addTask {
                    let reply = try await concurrent.request(["op": "record", "text": "\(index)+100"])
                    return reply.data["real"] as? String ?? "invalid"
                }
            }
            var answers: [String] = []
            for try await answer in group { answers.append(answer) }
            return answers
        }
        check(Set(answers) == Set((101...132).map(String.init)), "concurrent requests serialize through one document queue")

        let history = NeoStore(directory: directory.appendingPathComponent("history"))
        await history.waitUntilReady()
        check(!history.canUndo && !history.canRedo, "new document starts without history")
        history.draft = "5+7"; await history.calculateAsync()
        let calculated = history.fullText
        check(history.canUndo && !history.canRedo, "calculation creates one undo action")
        history.undo()
        check(history.transcript.isEmpty && history.draft == "5+7" && history.canRedo, "undo restores submitted formula as unsent draft")
        check(history.reply.catalog("variables").first { $0["name"] as? String == "#" }?["real"] as? String == "12",
              "document undo neither resets nor recalculates the core")
        history.redo()
        check(history.fullText == calculated && history.draft.isEmpty && history.canUndo, "redo restores exact calculation output")
        history.undo(); history.draft = "8+9"
        check(!history.canRedo, "new draft editing discards obsolete redo history")
        await history.calculateAsync()
        history.undo()
        let undone = try JSONDecoder().decode(NeoStore.SavedState.self, from: Data(contentsOf: history.directory.appendingPathComponent("state.json")))
        check(undone.document.transcript.isEmpty && undone.document.draft == "8+9", "undo persists the restored draft and document")
        await history.newDocumentAsync()
        check(!history.canUndo && !history.canRedo, "new document clears both history stacks")
        history.replaceDraft("reused")
        history.undo()
        check(history.draft.isEmpty && history.canRedo, "programmatic draft replacement has atomic undo")
        history.redo()
        check(history.draft == "reused", "programmatic draft replacement has atomic redo")
        await history.newDocumentAsync()
        history.insert("sin(")
        check(history.canUndo && history.draft == "sin(", "catalog insertion is undoable")
        history.undo(); check(history.draft.isEmpty && history.canRedo, "insertion undo restores earlier draft")
        history.redo(); check(history.draft == "sin(", "insertion redo restores inserted text")
        await history.newDocumentAsync()
        history.setAppearance("classic"); history.setTranscript("1+2"); history.selection = NSRange(location: 3, length: 0)
        await history.calculateLineAsync(NSRange(location: 0, length: 3))
        history.undo()
        check(history.fullText == "1+2" && history.selection.location == 3, "line-calculation undo restores exact document and cursor")
        history.redo()
        check(history.transcript == "1+2\n=3\n", "line-calculation redo restores generated result")
        history.setTranscript("2+4\n=999\n")
        await history.recalculateAsync(); history.undo()
        check(history.transcript == "2+4\n=999\n", "recalculation undo restores previous visible output without rerunning formulas")
        history.redo()
        check(history.transcript == "2+4\n=6\n", "recalculation redo restores the computed document")
        try await history.importUTF8(Data("x=5".utf8), name: "Imported")
        check(!history.canUndo && !history.canRedo, "imported document begins its own history")
        history.setAppearance("modern"); history.replaceDraft("😀+2")
        history.setAppearance("classic")
        check(history.selection.location == (history.fullText as NSString).length, "switching to classic places cursor at the full document end")
        history.setAppearance("modern")
        check(history.selection.location == (history.draft as NSString).length, "switching to modern uses draft-relative UTF-16 cursor")
        history.selection = NSRange(location: 999, length: 999)
        history.saveNow()
        let cursorRestart = NeoStore(directory: history.directory); await cursorRestart.waitUntilReady()
        check(cursorRestart.selection == NSRange(location: (history.draft as NSString).length, length: 0), "modern cold-start cursor clamps to draft length, not full transcript")
        await history.newDocumentAsync()
        history.draft = "v=1"; await history.calculateAsync()
        history.replaceDraft("2+3"); history.selection = NSRange(location: 1, length: 0)
        await history.calculateAsync(); history.setAppearance("classic"); history.undo()
        check(history.fullText == "v=1\n2+3" && history.selection.location == 5, "undo converts draft-relative cursor when presentation mode changed")

        let corruptDirectory = directory.appendingPathComponent("corrupt")
        try FileManager.default.createDirectory(at: corruptDirectory, withIntermediateDirectories: true)
        let corrupt = Data("{not-json".utf8)
        try corrupt.write(to: corruptDirectory.appendingPathComponent("state.json"))
        let recovery = NeoStore(directory: corruptDirectory); await recovery.waitUntilReady()
        check(recovery.error != nil, "corrupt persistence is reported")
        do { try recovery.persistNow(); check(false, "corrupt saved data must not be overwritten") } catch {}
        check(try Data(contentsOf: corruptDirectory.appendingPathComponent("state.json")) == corrupt, "recovery preserves the original corrupt file")
        do { try await recovery.saveUnits([smoot]); check(false, "failed unit persistence must reject installation") } catch {}
        await recovery.calculateExpressionAsync("smoot")
        check(!recovery.reply.ok && recovery.units.isEmpty, "failed persistence never installs an otherwise unsaved unit")
    }
}

#if !NEO_HOST_TEST
final class NeoModelTests: XCTestCase {
    @MainActor
    func testSharedModelAndUnchangedCore() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("PhyxNeoTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try await NeoSharedChecks.run(directory: directory) { success, message in XCTAssertTrue(success, message) }
    }
}
#endif
