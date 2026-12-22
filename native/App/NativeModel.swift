import AppKit

let nativeVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.1.0"

struct UserUnit: Codable, Equatable {
    var name: String
    var symbol: String
    var definition: String
    var json: [String: Any] { ["name": name, "symbol": symbol, "definition": definition] }
}

struct NativeSettings: Codable {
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
    var engineJSON: [String: Any] {
        ["precision": precision, "decimalSeparator": decimalSeparator,
         "unitMode": unitMode, "prefixMode": prefixMode, "format": format,
         "imaginaryUnit": imaginaryUnit, "fractions": fractions, "language": language]
    }
}

final class Preferences {
    static let shared = Preferences()
    let directory: URL
    var settings = NativeSettings()
    private(set) var units: [UserUnit] = []
    private(set) var loadError: String?
    var onChange: (() -> Void)?
    private var unitsOnDisk: Data?

    init() {
        if let override = ProcessInfo.processInfo.environment["PHYX_NATIVE_DATA_DIR"] {
            directory = URL(fileURLWithPath: override, isDirectory: true)
        } else {
            directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("PhyxCalcNative", isDirectory: true)
        }
        do {
            let file = directory.appendingPathComponent("settings.json")
            if FileManager.default.fileExists(atPath: file.path) {
                settings = try JSONDecoder().decode(NativeSettings.self, from: Data(contentsOf: file))
            }
            let fileUnits = directory.appendingPathComponent("user-units.json")
            if FileManager.default.fileExists(atPath: fileUnits.path) {
                let data = try Data(contentsOf: fileUnits)
                let document = try JSONDecoder().decode(UnitFile.self, from: data)
                guard document.version == 1, document.units.count <= 1024 else { throw NativeError.invalidUnits }
                units = document.units; unitsOnDisk = data
            }
        } catch { loadError = "Einstellungen oder Einheiten konnten nicht gelesen werden: \(error)" }
    }
    struct UnitFile: Codable { let version: Int; let units: [UserUnit] }
    func save() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(settings).write(to: directory.appendingPathComponent("settings.json"), options: .atomic)
        onChange?()
    }
    func saveUnits(_ entries: [UserUnit]) throws {
        guard loadError == nil else { throw NativeError.message(loadError!) }
        let file = directory.appendingPathComponent("user-units.json")
        let current = try? Data(contentsOf: file)
        guard current == unitsOnDisk else { throw NativeError.message(L("Die Einheiten wurden außerhalb der App verändert. Bitte starte die App neu.", "Units changed outside the app. Please restart.")) }
        let data = try JSONEncoder().encode(UnitFile(version: 1, units: entries))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        units = entries; unitsOnDisk = data; onChange?()
    }
}

func L(_ german: String, _ english: String) -> String {
    Preferences.shared.settings.language == "en" ? english : german
}

enum NativeError: LocalizedError {
    case invalidUnits, invalidResponse, message(String)
    var errorDescription: String? {
        switch self {
        case .invalidUnits: return L("Ungültige Datei mit eigenen Einheiten.", "Invalid custom units file.")
        case .invalidResponse: return L("Der Rechenkern hat keine gültige Antwort geliefert.", "The calculator returned an invalid response.")
        case .message(let message): return message
        }
    }
}

struct EngineReply {
    let data: [String: Any]
    var ok: Bool { data["ok"] as? Bool ?? false }
    var transcript: String { data["transcript"] as? String ?? "" }
    var events: [[String: Any]] { data["events"] as? [[String: Any]] ?? [] }
    var error: String? { data["error"] as? String }
    func catalog(_ key: String) -> [[String: Any]] {
        if let entries = data[key] as? [[String: Any]] { return entries }
        return (data[key] as? [String] ?? []).map { ["name": $0, "symbol": $0] }
    }
}

final class CalculationEngine: @unchecked Sendable {
    private let handle: UnsafeMutableRawPointer
    private let lock = NSLock()
    init() throws {
        guard let pointer = phyx_engine_create() else { throw NativeError.invalidResponse }
        handle = pointer
    }
    deinit { phyx_engine_destroy(handle) }
    func request(_ payload: [String: Any]) throws -> EngineReply {
        let json = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        let input = String(decoding: json, as: UTF8.self)
        lock.lock(); defer { lock.unlock() }
        guard let result = input.withCString({ phyx_engine_request(handle, $0) }) else { throw NativeError.invalidResponse }
        defer { phyx_engine_free(result) }
        let raw = Data(String(cString: result).utf8)
        guard let object = try JSONSerialization.jsonObject(with: raw) as? [String: Any] else { throw NativeError.invalidResponse }
        return EngineReply(data: object)
    }
    func evaluate(_ text: String, reset: Bool, settings: NativeSettings, units: [UserUnit]) throws -> EngineReply {
        try request(["op": "evaluate", "text": text, "reset": reset,
                     "settings": settings.engineJSON, "customUnits": units.map(\.json)])
    }
    func validate(_ units: [UserUnit]) throws {
        let reply = try request(["op": "validateUnits", "customUnits": units.map(\.json), "settings": Preferences.shared.settings.engineJSON])
        guard reply.ok else { throw NativeError.message(reply.error ?? L("Ungültige Einheit.", "Invalid unit.")) }
    }
}

struct CalculationCard {
    var input: String
    var output: String
    var hasError: Bool
}

func copyText(_ value: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(value, forType: .string)
}

func showError(_ error: Error, for window: NSWindow? = nil) {
    let alert = NSAlert()
    alert.messageText = L("Vorgang fehlgeschlagen", "Unable to complete operation")
    alert.informativeText = error.localizedDescription
    alert.alertStyle = .warning
    if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
}

extension NSView {
    func pin(to parent: NSView, inset: CGFloat = 0) {
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset)
        ])
    }
}

func label(_ text: String, size: CGFloat = 13, weight: NSFont.Weight = .regular) -> NSTextField {
    let field = NSTextField(labelWithString: text)
    field.font = .systemFont(ofSize: size, weight: weight)
    field.lineBreakMode = .byTruncatingTail
    return field
}

final class ActionButton: NSButton {
    var handler: (() -> Void)?
    convenience init(_ title: String, symbol: String? = nil, action: @escaping () -> Void) {
        self.init(frame: .zero)
        self.title = title; handler = action; target = self; self.action = #selector(invoke)
        bezelStyle = .rounded; setButtonType(.momentaryPushIn)
        if let symbol { image = NSImage(systemSymbolName: symbol, accessibilityDescription: title); imagePosition = .imageLeading }
    }
    @objc private func invoke() { handler?() }
}

final class FlippedView: NSView { override var isFlipped: Bool { true } }

class BackgroundView: NSView {
    override var isOpaque: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill(); bounds.fill()
    }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); needsDisplay = true }
}
