import Foundation

struct NeoUnit: Codable, Equatable, Identifiable, Sendable {
    var name: String
    var symbol: String
    var definition: String
    var id: String { symbol }
    var json: [String: Any] { ["name": name, "symbol": symbol, "definition": definition] }
}

struct NeoSettings: Codable, Equatable, Sendable {
    var language = "de"
    var appearance = "modern"
    var decimalSeparator = "auto"
    var precision = 15
    var unitMode = 1
    var prefixMode = 1
    var format = "g"
    var imaginaryUnit = "i"
    var fractions = false
    var classicFont = "Arial"
    var classicFontSize = 15.0
    var overview = false

    init() {}
    enum CodingKeys: String, CodingKey {
        case language, appearance, decimalSeparator, precision, unitMode, prefixMode
        case format, imaginaryUnit, fractions, classicFont, classicFontSize, overview
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T { (try? c.decode(T.self, forKey: key)) ?? fallback }
        language = value(.language, "de"); appearance = value(.appearance, "modern")
        decimalSeparator = value(.decimalSeparator, "auto"); precision = value(.precision, 15)
        unitMode = value(.unitMode, 1); prefixMode = value(.prefixMode, 1)
        format = value(.format, "g"); imaginaryUnit = value(.imaginaryUnit, "i")
        fractions = value(.fractions, false); classicFont = value(.classicFont, "Arial")
        classicFontSize = value(.classicFontSize, 15.0); overview = value(.overview, false)
        self = normalized
    }
    var normalized: NeoSettings {
        var copy = self
        if !["de", "en"].contains(copy.language) { copy.language = "de" }
        if !["modern", "classic"].contains(copy.appearance) { copy.appearance = "modern" }
        if !["auto", "comma", "point"].contains(copy.decimalSeparator) { copy.decimalSeparator = "auto" }
        if !(1...21).contains(copy.precision) { copy.precision = 15 }
        if !(1...3).contains(copy.unitMode) { copy.unitMode = 1 }
        if !(1...2).contains(copy.prefixMode) { copy.prefixMode = 1 }
        if !["g", "G", "e", "E", "f", "F"].contains(copy.format) { copy.format = "g" }
        if !["i", "j"].contains(copy.imaginaryUnit) { copy.imaginaryUnit = "i" }
        if copy.classicFont.isEmpty { copy.classicFont = "Arial" }
        if !copy.classicFontSize.isFinite || !(8...40).contains(copy.classicFontSize) { copy.classicFontSize = 15 }
        return copy
    }
    var engineJSON: [String: Any] {
        let s = normalized
        return ["precision": s.precision, "decimalSeparator": s.decimalSeparator,
                "unitMode": s.unitMode, "prefixMode": s.prefixMode, "format": s.format,
                "imaginaryUnit": s.imaginaryUnit, "fractions": s.fractions, "language": s.language]
    }
    func text(_ german: String, _ english: String) -> String { language == "en" ? english : german }
}

struct NeoDocument: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var name = "PhyxCalc neo"
    var transcript = ""
    var draft = ""
    var selectionLocation = 0
    var selectionLength = 0
    var modifiedAt = Date()
    init(name: String = "PhyxCalc neo", transcript: String = "", draft: String = "") {
        self.name = name; self.transcript = transcript; self.draft = draft
    }
    enum CodingKeys: String, CodingKey { case id, name, transcript, draft, selectionLocation, selectionLength, modifiedAt }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        name = (try? c.decode(String.self, forKey: .name)) ?? "PhyxCalc neo"
        transcript = try c.decodeIfPresent(String.self, forKey: .transcript) ?? ""
        draft = try c.decodeIfPresent(String.self, forKey: .draft) ?? ""
        selectionLocation = max(0, (try? c.decode(Int.self, forKey: .selectionLocation)) ?? 0)
        selectionLength = max(0, (try? c.decode(Int.self, forKey: .selectionLength)) ?? 0)
        modifiedAt = (try? c.decode(Date.self, forKey: .modifiedAt)) ?? Date()
    }
    var fullText: String {
        guard !draft.isEmpty else { return transcript }
        return transcript + (transcript.isEmpty || transcript.hasSuffix("\n") ? "" : "\n") + draft
    }
}

struct NeoCard: Identifiable, Equatable, Sendable {
    var id: Int
    var input: String
    var output: String
    var hasError: Bool
}

struct NeoReply: @unchecked Sendable {
    let data: [String: Any]
    var ok: Bool { data["ok"] as? Bool ?? false }
    var transcript: String { data["transcript"] as? String ?? "" }
    var events: [[String: Any]] { data["events"] as? [[String: Any]] ?? [] }
    var error: String? { data["error"] as? String }
    func catalog(_ key: String) -> [[String: Any]] {
        if let rows = data[key] as? [[String: Any]] { return rows }
        return (data[key] as? [String] ?? []).map { ["name": $0, "symbol": $0] }
    }
}

enum NeoError: LocalizedError {
    case invalidResponse, invalidUTF8, message(String)
    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Der Rechenkern hat keine gültige Antwort geliefert."
        case .invalidUTF8: return "Die Datei enthält keinen gültigen UTF-8-Text."
        case .message(let text): return text
        }
    }
}

/// One document owns one serial queue and one unchanged C ABI handle. Only JSON
/// strings cross the boundary; numeric strings are never converted to Double.
final class NeoEngine: @unchecked Sendable {
    private let queue: DispatchQueue
    private let marker = DispatchSpecificKey<Bool>()
    private let handle: UnsafeMutableRawPointer
    init() throws {
        queue = DispatchQueue(label: "org.phyxcalc.neo.document.\(UUID().uuidString)", qos: .userInitiated)
        guard let pointer = queue.sync(execute: { phyx_engine_create() }) else { throw NeoError.invalidResponse }
        handle = pointer
        queue.setSpecific(key: marker, value: true)
    }
    deinit {
        let pointer = handle
        if DispatchQueue.getSpecific(key: marker) == true { phyx_engine_destroy(pointer) }
        else { queue.sync { phyx_engine_destroy(pointer) } }
    }
    func request(_ payload: [String: Any]) async throws -> NeoReply {
        let bytes = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        let input = String(decoding: bytes, as: UTF8.self)
        return try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                do {
                    guard let result = input.withCString({ phyx_engine_request(handle, $0) }) else { throw NeoError.invalidResponse }
                    defer { phyx_engine_free(result) }
                    let data = Data(String(cString: result).utf8)
                    guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw NeoError.invalidResponse }
                    continuation.resume(returning: NeoReply(data: object))
                } catch { continuation.resume(throwing: error) }
            }
        }
    }
    func evaluate(_ text: String, reset: Bool = false, settings: NeoSettings, units: [NeoUnit]) async throws -> NeoReply {
        try await request(["op": "evaluate", "text": text, "reset": reset,
                           "settings": settings.engineJSON, "customUnits": units.map(\.json)])
    }
    func evaluateLine(_ text: String, line: Int, caret: Int, advance: Bool = true,
                      settings: NeoSettings, units: [NeoUnit]) async throws -> NeoReply {
        try await request(["op": "evaluateLine", "text": text, "line": line, "caret": caret, "advance": advance,
                           "settings": settings.engineJSON, "customUnits": units.map(\.json)])
    }
    func configure(settings: NeoSettings, units: [NeoUnit]) async throws -> NeoReply {
        try await request(["op": "configure", "settings": settings.engineJSON, "customUnits": units.map(\.json)])
    }
}
