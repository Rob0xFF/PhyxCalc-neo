import Foundation
import Combine

@MainActor
final class NeoStore: ObservableObject {
    @Published var settings: NeoSettings {
        didSet {
            if oldValue.appearance != settings.appearance {
                classicDraftPrefix = settings.appearance == "classic" && !draft.isEmpty ? transcriptPrefix : nil
                selection = NSRange(location: ((settings.appearance == "classic" ? fullText : draft) as NSString).length, length: 0)
            }
            scheduleSave(); scheduleConfiguration()
        }
    }
    @Published private(set) var currentDocument: NeoDocument
    @Published var draft: String {
        didSet {
            currentDocument.draft = draft
            if oldValue != draft { invalidateRedo() }
            touched(); scheduleSave()
        }
    }
    @Published var selection: NSRange {
        didSet {
            currentDocument.selectionLocation = max(0, selection.location == NSNotFound ? 0 : selection.location)
            currentDocument.selectionLength = max(0, selection.length)
            scheduleSave()
        }
    }
    @Published private(set) var units: [NeoUnit]
    @Published private(set) var reply = NeoReply(data: [:])
    @Published private(set) var busy = true
    @Published var error: String?
    let directory: URL
    private var engine: NeoEngine?
    private var bootstrap: Task<Void, Never>?
    private var saveTask: Task<Void, Never>?
    private var configureTask: Task<Void, Never>?
    private var persistenceBlocked = false
    private var revision = 0
    private var classicDraftPrefix: String?
    private struct HistoryEntry {
        var transcript: String
        var draft: String
        var selection: NSRange
        var classicDraftPrefix: String?
        var classic: Bool
    }
    private var undoHistory: [HistoryEntry] = []
    private var redoHistory: [HistoryEntry] = []
    private var restoringHistory = false
    @Published private var undoCount = 0
    @Published private var redoCount = 0

    struct SavedState: Codable {
        var version = 1
        var settings: NeoSettings
        var units: [NeoUnit]
        var document: NeoDocument
        init(settings: NeoSettings, units: [NeoUnit], document: NeoDocument) {
            self.settings = settings; self.units = units; self.document = document
        }
        enum CodingKeys: String, CodingKey { case version, settings, units, document }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
            guard version == 1 else { throw NeoError.message("Diese Dokumentversion wird nicht unterstützt.") }
            settings = try c.decodeIfPresent(NeoSettings.self, forKey: .settings) ?? NeoSettings()
            units = try c.decodeIfPresent([NeoUnit].self, forKey: .units) ?? []
            guard units.count <= 1024 else { throw NeoError.message("Zu viele eigene Einheiten.") }
            document = try c.decodeIfPresent(NeoDocument.self, forKey: .document) ?? NeoDocument()
        }
    }

    init(directory: URL? = nil) {
        let fallback = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.directory = directory ?? ProcessInfo.processInfo.environment["PHYX_NEO_DATA_DIR"].map {
            URL(fileURLWithPath: $0, isDirectory: true)
        } ?? fallback.appendingPathComponent("PhyxCalcNeoMobile", isDirectory: true)
        var state = SavedState(settings: NeoSettings(), units: [], document: NeoDocument())
        var loadError: Error?
        let file = self.directory.appendingPathComponent("state.json")
        if FileManager.default.fileExists(atPath: file.path) {
            do { state = try JSONDecoder().decode(SavedState.self, from: Data(contentsOf: file)) }
            catch { loadError = error }
        }
        settings = state.settings; units = state.units; currentDocument = state.document; draft = state.document.draft
        let length = ((state.settings.appearance == "classic" ? state.document.fullText : state.document.draft) as NSString).length
        let location = min(state.document.selectionLocation, length)
        selection = NSRange(location: location, length: min(state.document.selectionLength, length - location))
        if settings.appearance == "classic", !draft.isEmpty { classicDraftPrefix = transcriptPrefix }
        persistenceBlocked = loadError != nil
        if let loadError { error = "Gespeicherte Daten konnten nicht gelesen werden. Die Datei bleibt unverändert. \(loadError.localizedDescription)" }
        bootstrap = Task { [weak self] in await self?.restoreCore() }
    }

    var transcript: String { currentDocument.transcript }
    var fullText: String { currentDocument.fullText }
    var currentText: String { fullText }
    var title: String { currentDocument.name }
    var isClassic: Bool { settings.appearance == "classic" }
    var canUndo: Bool { !busy && undoCount > 0 }
    var canRedo: Bool { !busy && redoCount > 0 }
    private var transcriptPrefix: String { transcript + (transcript.isEmpty || transcript.hasSuffix("\n") ? "" : "\n") }
    var cards: [NeoCard] {
        var result: [NeoCard] = [], input: [String] = [], output: [String] = []
        func finish() {
            if !input.isEmpty || !output.isEmpty {
                result.append(NeoCard(id: result.count, input: input.joined(separator: "\n"), output: output.joined(separator: "\n"),
                                      hasError: output.contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("=>") }))
            }
            input = []; output = []
        }
        for line in transcript.components(separatedBy: "\n") {
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("=") { output.append(line) }
            else {
                if !output.isEmpty { finish() }
                if !line.isEmpty { input.append(line) }
            }
        }
        finish()
        return result
    }

    func waitUntilReady() async { await bootstrap?.value }
    private func restoreCore() async {
        do {
            let worker = try NeoEngine(); engine = worker
            let response = try await worker.evaluate(transcript, reset: true, settings: settings, units: units)
            try checkTransport(response)
            // Match Mac open(): rebuild state without replacing saved results
            // or evaluating the separate, unsubmitted draft.
            reply = response
        } catch { report(error) }
        busy = false
    }
    private func touched() { currentDocument.modifiedAt = Date() }
    private func historyEntry() -> HistoryEntry {
        HistoryEntry(transcript: transcript, draft: draft, selection: selection, classicDraftPrefix: classicDraftPrefix, classic: isClassic)
    }
    private func updateHistoryCounts() { undoCount = undoHistory.count; redoCount = redoHistory.count }
    private func invalidateRedo() {
        guard !restoringHistory else { return }
        redoHistory.removeAll(); updateHistoryCounts()
    }
    private func remember(_ previous: HistoryEntry) {
        guard previous.transcript != transcript || previous.draft != draft else { return }
        undoHistory.append(previous)
        if undoHistory.count > 100 { undoHistory.removeFirst(undoHistory.count - 100) }
        redoHistory.removeAll(); updateHistoryCounts()
    }
    private func clearHistory() { undoHistory.removeAll(); redoHistory.removeAll(); updateHistoryCounts() }
    private func restore(_ entry: HistoryEntry) {
        restoringHistory = true
        currentDocument.transcript = entry.transcript; draft = entry.draft
        var caret = entry.selection.location == NSNotFound ? 0 : max(0, entry.selection.location)
        if entry.classic != isClassic {
            let prefixLength = (transcriptPrefix as NSString).length
            if isClassic { caret += prefixLength }
            else { caret = caret >= prefixLength ? caret - prefixLength : (draft as NSString).length }
        }
        let limit = ((isClassic ? fullText : draft) as NSString).length
        caret = min(caret, limit)
        selection = NSRange(location: caret, length: max(0, min(entry.selection.length, limit - caret)))
        classicDraftPrefix = isClassic && !draft.isEmpty ? transcriptPrefix : entry.classicDraftPrefix
        restoringHistory = false
        touched(); updateHistoryCounts(); saveNow()
    }
    /// Like Mac2.1's document undo, this restores the visible document only.
    /// Re-evaluating would redraw random assignments and alter calculator state.
    func undo() {
        guard !busy, let previous = undoHistory.popLast() else { return }
        redoHistory.append(historyEntry()); restore(previous)
    }
    func redo() {
        guard !busy, let next = redoHistory.popLast() else { return }
        undoHistory.append(historyEntry()); restore(next)
    }
    private func report(_ problem: Error) {
        if case NeoError.invalidUTF8 = problem { error = settings.text("Die Datei enthält keinen gültigen UTF-8-Text.", "The file is not valid UTF-8 text.") }
        else if case NeoError.invalidResponse = problem { error = settings.text("Der Rechenkern hat keine gültige Antwort geliefert.", "The calculator returned an invalid response.") }
        else { error = problem.localizedDescription }
    }
    private func checkTransport(_ response: NeoReply) throws {
        if !response.ok, let message = response.error, response.transcript.isEmpty, response.events.isEmpty {
            throw NeoError.message(message)
        }
    }
    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 200_000_000) } catch { return }
            self?.saveNow()
        }
    }
    func persistNow() throws {
        guard !persistenceBlocked else { throw NeoError.message(settings.text("Die gespeicherte Datei konnte nicht gelesen werden und wird nicht überschrieben.", "The saved file could not be read and will not be overwritten.")) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(SavedState(settings: settings.normalized, units: units, document: currentDocument))
        try data.write(to: directory.appendingPathComponent("state.json"), options: .atomic)
    }
    func saveNow() {
        saveTask?.cancel(); saveTask = nil
        do { try persistNow() } catch { report(error) }
    }
    private func scheduleConfiguration() {
        configureTask?.cancel()
        configureTask = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 150_000_000) } catch { return }
            guard let self else { return }
            await self.waitUntilReady()
            guard !Task.isCancelled, let worker = self.engine else { return }
            let startRevision = self.revision
            do {
                let result = try await worker.configure(settings: self.settings, units: self.units)
                try self.checkTransport(result)
                if !self.busy, self.revision == startRevision { self.reply = result }
            } catch { self.report(error) }
        }
    }
    func updateSettings(_ next: NeoSettings) { settings = next.normalized }
    func setAppearance(_ appearance: String) {
        var next = settings; next.appearance = appearance; updateSettings(next)
    }
    func renameDocument(_ name: String) {
        currentDocument.name = name.isEmpty ? "PhyxCalc neo" : name; touched(); scheduleSave()
    }
    func setTranscript(_ text: String) {
        guard !busy else { return }
        if text != fullText { invalidateRedo() }
        if isClassic, let prefix = classicDraftPrefix, text.hasPrefix(prefix) {
            currentDocument.transcript = prefix
            draft = String(text.dropFirst(prefix.count))
        } else {
            currentDocument.transcript = text
            draft = ""; classicDraftPrefix = nil
        }
        let count = ((isClassic ? fullText : draft) as NSString).length
        selection = NSRange(location: max(0, min(selection.location == NSNotFound ? 0 : selection.location, count)), length: 0)
        touched(); scheduleSave()
    }
    func setDraft(_ text: String) { draft = text }
    /// Programmatic replacement (catalog insertion/reuse). Ordinary typing can
    /// keep using the published draft binding and the editor's native undo.
    func replaceDraft(_ text: String) {
        guard !busy else { return }
        let previous = historyEntry()
        draft = text
        selection = NSRange(location: (text as NSString).length, length: 0)
        remember(previous)
    }
    func insert(_ text: String) {
        guard !busy else { return }
        let previous = historyEntry()
        if isClassic {
            let source = fullText as NSString
            let location = max(0, min(selection.location == NSNotFound ? 0 : selection.location, source.length))
            let range = NSRange(location: location, length: max(0, min(selection.length, source.length - location)))
            setTranscript(source.replacingCharacters(in: range, with: text))
            selection = NSRange(location: location + (text as NSString).length, length: 0)
        } else { draft += text; selection = NSRange(location: (draft as NSString).length, length: 0) }
        remember(previous)
    }

    func calculate() { Task { await calculateAsync() } }
    func calculateAsync() async {
        await submit(draft, clearDraft: true)
    }
    func calculateExpression(_ text: String) { Task { await calculateExpressionAsync(text) } }
    func calculateExpressionAsync(_ text: String) async {
        await submit(text, clearDraft: false)
    }
    private func submit(_ input: String, clearDraft: Bool) async {
        await waitUntilReady()
        guard !busy, let worker = engine else { return }
        busy = true; revision += 1; defer { busy = false }
        let previous = historyEntry()
        do {
            let result = try await worker.evaluate(input, reset: false, settings: settings, units: units)
            try checkTransport(result)
            if !currentDocument.transcript.isEmpty && !currentDocument.transcript.hasSuffix("\n") { currentDocument.transcript += "\n" }
            currentDocument.transcript += result.transcript
            if !currentDocument.transcript.hasSuffix("\n") { currentDocument.transcript += "\n" }
            if clearDraft && draft == input {
                draft = ""; classicDraftPrefix = nil
                if !isClassic { selection = NSRange(location: 0, length: 0) }
            }
            else if classicDraftPrefix != nil { classicDraftPrefix = transcriptPrefix }
            reply = result; touched(); remember(previous); saveNow()
        } catch { report(error) }
    }
    func calculateLine(_ range: NSRange, advance: Bool = true) { Task { await calculateLineAsync(range, advance: advance) } }
    func calculateLineAsync(_ range: NSRange, advance: Bool = true) async {
        await waitUntilReady()
        guard !busy, let worker = engine else { return }
        let text = fullText, source = text as NSString
        guard range.location != NSNotFound, range.location >= 0, range.length >= 0,
              range.location <= source.length, range.length <= source.length - range.location else { return }
        // The original document layer normalizes CRLF, CR and paragraph
        // separators before applying UTF-16 positions. Soft U+2028 remains
        // inside its block, just as in the unchanged C ABI document parser.
        func normalized(_ value: String) -> String {
            value.replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\r", with: "\n")
                .replacingOccurrences(of: "\u{2029}", with: "\n")
        }
        let line = normalized(source.substring(to: range.location)).components(separatedBy: "\n").count - 1
        let originalCaret = max(0, min(selection.location == NSNotFound ? range.location : selection.location, source.length))
        let caret = (normalized(source.substring(to: originalCaret)) as NSString).length
        busy = true; revision += 1; defer { busy = false }
        let previous = historyEntry()
        do {
            let result = try await worker.evaluateLine(text, line: line, caret: caret, advance: advance, settings: settings, units: units)
            try checkTransport(result)
            currentDocument.transcript = result.transcript; draft = ""; reply = result
            classicDraftPrefix = nil
            let count = (result.transcript as NSString).length
            selection = NSRange(location: max(0, min(result.data["caret"] as? Int ?? caret, count)), length: 0)
            touched(); remember(previous); saveNow()
        } catch { report(error) }
    }
    func recalculate() { Task { await recalculateAsync() } }
    func recalculateAsync() async {
        await waitUntilReady()
        guard !busy, let worker = engine else { return }
        busy = true; revision += 1; defer { busy = false }
        let previous = historyEntry()
        do {
            let result = try await worker.evaluate(fullText, reset: false, settings: settings, units: units)
            try checkTransport(result)
            currentDocument.transcript = result.transcript; draft = ""; reply = result
            classicDraftPrefix = nil
            selection = NSRange(location: isClassic ? max(0, min(selection.location == NSNotFound ? 0 : selection.location, (transcript as NSString).length)) : 0, length: 0)
            touched(); remember(previous); saveNow()
        } catch { report(error) }
    }
    func newDocument() { Task { await newDocumentAsync() } }
    func newDocumentAsync() async {
        await waitUntilReady()
        guard !busy else { return }
        busy = true; revision += 1; defer { busy = false }
        do {
            let worker = try NeoEngine()
            let result = try await worker.evaluate("", reset: true, settings: settings, units: units)
            try checkTransport(result)
            engine = worker; currentDocument = NeoDocument(); draft = ""; selection = NSRange(location: 0, length: 0); reply = result
            classicDraftPrefix = nil
            clearHistory()
            saveNow()
        } catch { report(error) }
    }
    func importUTF8(_ data: Data, name: String = "PhyxCalc neo") async throws {
        guard var text = String(data: data, encoding: .utf8) else {
            throw NeoError.message(settings.text("Die Datei enthält keinen gültigen UTF-8-Text.", "The file is not valid UTF-8 text."))
        }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        await waitUntilReady()
        guard !busy else { throw NeoError.message(settings.text("Die Berechnung läuft noch.", "A calculation is still running.")) }
        busy = true; revision += 1; defer { busy = false }
        let worker = try NeoEngine()
        let result = try await worker.evaluate(text, reset: true, settings: settings, units: units)
        try checkTransport(result)
        engine = worker; currentDocument = NeoDocument(name: name, transcript: text); draft = ""; selection = NSRange(location: 0, length: 0); reply = result
        classicDraftPrefix = nil
        clearHistory()
        try persistNow()
    }
    func exportUTF8() -> Data { Data(fullText.utf8) }

    func validateUnits(_ candidates: [NeoUnit]) async throws {
        let validator = try NeoEngine()
        let result = try await validator.request(["op": "validateUnits", "customUnits": candidates.map(\.json), "settings": settings.engineJSON])
        guard result.ok else { throw NeoError.message(result.error ?? settings.text("Ungültige Einheit.", "Invalid unit.")) }
    }
    func saveUnits(_ candidates: [NeoUnit]) async throws {
        await waitUntilReady()
        guard !busy, let worker = engine else { throw NeoError.message(settings.text("Die Berechnung läuft noch.", "A calculation is still running.")) }
        busy = true; revision += 1; defer { busy = false }
        try await validateUnits(candidates)
        // Adding units preserves all live variables/list state. Redefinition or
        // removal requires a fresh session because the unchanged ABI only adds
        // units to a live calculator; reconstruct from the saved source then.
        let onlyAdds = units.allSatisfy { old in candidates.contains(old) }
        let nextEngine = onlyAdds ? worker : try NeoEngine()
        let previous = units
        units = candidates
        do { try persistNow() }
        catch { units = previous; throw error }
        do {
            let result = try await (onlyAdds
                ? nextEngine.configure(settings: settings, units: candidates)
                : nextEngine.evaluate(transcript, reset: true, settings: settings, units: candidates))
            try checkTransport(result)
            engine = nextEngine; reply = result
        } catch {
            units = previous
            try? persistNow()
            throw error
        }
    }
}
