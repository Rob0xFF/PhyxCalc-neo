import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct NeoCatalogView: View {
    let reply: NeoReply
    let language: String
    let onInsert: (String) -> Void
    let onUnits: () -> Void
    @NeoViewState private var category = "variables"
    @NeoViewState private var search = ""
    private func t(_ de: String, _ en: String) -> String { language == "en" ? en : de }
    private var rows: [[String: Any]] {
        reply.catalog(category).filter { row in
            let symbol = row["symbol"] as? String ?? row["name"] as? String ?? ""
            return symbol != "#" && (search.isEmpty || row.values.contains { String(describing: $0).localizedCaseInsensitiveContains(search) })
        }
    }
    var body: some View {
        VStack(spacing: 0) {
            Picker(t("Übersicht", "Overview"), selection: $category) {
                Text(t("Variablen", "Variables")).tag("variables")
                Text(t("Einheiten", "Units")).tag("units")
                Text(t("Konstanten", "Constants")).tag("constants")
                Text(t("Funktionen", "Functions")).tag("functions")
            }.pickerStyle(.menu).padding(.horizontal).padding(.top, 12)
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(t("Suchen", "Search"), text: $search).textFieldStyle(.plain)
            }.padding(10).background(.quaternary, in: RoundedRectangle(cornerRadius: 12)).padding(12)
            List(Array(rows.enumerated()), id: \.offset) { _, row in
                let symbol = row["symbol"] as? String ?? row["name"] as? String ?? ""
                Button { onInsert(category == "functions" ? symbol + "(" : symbol) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(symbol).font(.system(.body, design: .monospaced, weight: .medium)).foregroundStyle(.primary)
                            Spacer(minLength: 8)
                            if let unit = row["unit"] as? String, !unit.isEmpty { Text(unit).font(.caption).foregroundStyle(.secondary) }
                        }
                        if let value = row["value"] as? String, !value.isEmpty {
                            Text(value).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                        } else if let name = row["name"] as? String, name != symbol {
                            Text(name).font(.caption).foregroundStyle(.secondary)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.buttonStyle(.plain)
            }.listStyle(.plain)
            Button(action: onUnits) { Label(t("Eigene Einheiten", "Custom units"), systemImage: "plus") }
                .buttonStyle(.glass).padding(12)
        }
    }
}

@MainActor
struct NeoSettingsView: View {
    @ObservedObject var store: NeoStore
    @Environment(\.dismiss) private var dismiss
    private func t(_ de: String, _ en: String) -> String { store.settings.language == "en" ? en : de }
    private func setting<T>(_ keyPath: WritableKeyPath<NeoSettings, T>) -> Binding<T> {
        Binding(get: { store.settings[keyPath: keyPath] }, set: { value in
            var next = store.settings; next[keyPath: keyPath] = value; store.updateSettings(next)
        })
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(t("Sprache", "Language"), selection: setting(\.language)) {
                        Text("Deutsch").tag("de"); Text("English").tag("en")
                    }
                    .accessibilityIdentifier("settings-language")
                    Picker(t("Darstellung", "Appearance"), selection: Binding(get: { store.settings.appearance }, set: { store.setAppearance($0) })) {
                        Text("Modern").tag("modern"); Text(t("Klassisch", "Classic")).tag("classic")
                    }
                }
                Section(t("Ausgabe", "Output")) {
                    Picker(t("Dezimalzeichen", "Decimal separator"), selection: setting(\.decimalSeparator)) {
                        Text(t("Automatisch", "Automatic")).tag("auto")
                        Text(t("Komma", "Comma")).tag("comma"); Text(t("Punkt", "Point")).tag("point")
                    }
                    Stepper(t("Ausgabestellen: ", "Output digits: ") + String(store.settings.precision), value: setting(\.precision), in: 1...21)
                    Picker(t("Zahlenformat", "Number format"), selection: setting(\.format)) {
                        Text(t("Allgemein", "General")).tag("g")
                        Text(t("Dezimal", "Decimal")).tag("f")
                        Text(t("Wissenschaftlich", "Scientific")).tag("e")
                    }
                    Toggle(t("Brüche", "Fractions"), isOn: setting(\.fractions))
                    Picker(t("Imaginäre Einheit", "Imaginary unit"), selection: setting(\.imaginaryUnit)) {
                        Text("i").tag("i"); Text("j").tag("j")
                    }
                }
                Section(t("Einheiten", "Units")) {
                    Picker(t("Darstellung", "Display"), selection: setting(\.unitMode)) {
                        Text(t("Kürzeste Einheit", "Shortest unit")).tag(1)
                        Text(t("Eingabeeinheit", "Input unit")).tag(2)
                        Text(t("Basiseinheiten", "Base units")).tag(3)
                    }
                    Toggle(t("Einheitenvorsätze", "Unit prefixes"), isOn: Binding(get: { store.settings.prefixMode == 1 }, set: { value in
                        var next = store.settings; next.prefixMode = value ? 1 : 2; store.updateSettings(next)
                    }))
                }
                Section(t("Klassische Ansicht", "Classic view")) {
                    Stepper(t("Schriftgröße: ", "Font size: ") + String(Int(store.settings.classicFontSize)), value: setting(\.classicFontSize), in: 12...28, step: 1)
                }
            }
            .navigationTitle(t("Einstellungen", "Settings"))
            .neoInlineTitle()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(t("Fertig", "Done")) { dismiss() } } }
        }
    }
}

@MainActor
struct NeoUnitsView: View {
    @ObservedObject var store: NeoStore
    @Environment(\.dismiss) private var dismiss
    @NeoViewState private var adding = false
    @NeoViewState private var importing = false
    @NeoViewState private var error: String?
    private func t(_ de: String, _ en: String) -> String { store.settings.language == "en" ? en : de }
    var body: some View {
        NavigationStack {
            List {
                ForEach(store.units) { unit in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(unit.name).font(.headline)
                        Text(unit.symbol + " = " + unit.definition).font(.system(.body, design: .monospaced))
                    }.swipeActions {
                        Button(t("Löschen", "Delete"), role: .destructive) { save(store.units.filter { $0.symbol != unit.symbol }) }
                    }
                }
            }
            .overlay { if store.units.isEmpty { Text(t("Keine eigenen Einheiten", "No custom units")).foregroundStyle(.secondary) } }
            .navigationTitle(t("Eigene Einheiten", "Custom units"))
            .neoInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(t("Fertig", "Done")) { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(t("Einheit hinzufügen", "Add unit"), systemImage: "plus") { adding = true }
                        Button(t("Einheiten importieren", "Import units"), systemImage: "square.and.arrow.down") { importing = true }
                    } label: { Image(systemName: "plus.circle") }
                    .disabled(store.busy)
                    .accessibilityLabel(t("Einheiten hinzufügen", "Add units"))
                }
            }
            .sheet(isPresented: $adding) { NeoUnitEditor(store: store) }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get(); let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
                    guard object?["version"] as? Int == 1, let entries = object?["units"] as? [[String: String]], entries.count <= 1024 else { throw CocoaError(.fileReadCorruptFile) }
                    let units = try entries.map { row -> NeoUnit in
                        guard let name = row["name"], let symbol = row["symbol"], let definition = row["definition"] else { throw CocoaError(.fileReadCorruptFile) }
                        return NeoUnit(name: name, symbol: symbol, definition: definition)
                    }
                    let existing = Set(store.units.map(\.symbol))
                    if units.contains(where: { existing.contains($0.symbol) }) {
                        error = t("Mindestens ein Symbol existiert bereits. Die Einheiten wurden nicht verändert.", "At least one symbol already exists. Units were not changed.")
                    } else { save(store.units + units) }
                } catch { self.error = error.localizedDescription }
            }
            .alert(t("Einheiten", "Units"), isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }
    private func save(_ values: [NeoUnit]) {
        Task { do { try await store.saveUnits(values) } catch { self.error = error.localizedDescription } }
    }
}

@MainActor
private struct NeoUnitEditor: View {
    @ObservedObject var store: NeoStore
    @Environment(\.dismiss) private var dismiss
    @NeoViewState private var name = ""
    @NeoViewState private var symbol = ""
    @NeoViewState private var definition = ""
    @NeoViewState private var saving = false
    @NeoViewState private var error: String?
    private func t(_ de: String, _ en: String) -> String { store.settings.language == "en" ? en : de }
    var body: some View {
        NavigationStack {
            Form {
                TextField(t("Name", "Name"), text: $name)
                TextField(t("Symbol", "Symbol"), text: $symbol).neoLiteralInput()
                TextField(t("Definition, z. B. 1,7018m", "Definition, e.g. 1.7018m"), text: $definition).neoLiteralInput()
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(t("Neue Einheit", "New unit"))
            .neoInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(t("Abbrechen", "Cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(t("Sichern", "Save")) {
                        saving = true
                        Task {
                            do {
                                let unit = NeoUnit(name: name.trimmingCharacters(in: .whitespaces), symbol: symbol.trimmingCharacters(in: .whitespaces), definition: definition.trimmingCharacters(in: .whitespaces))
                                try await store.saveUnits(store.units + [unit]); dismiss()
                            } catch { self.error = error.localizedDescription }
                            saving = false
                        }
                    }.disabled(saving || name.isEmpty || symbol.isEmpty || definition.isEmpty)
                }
            }
        }
    }
}

struct NeoCreditsView: View {
    let language: String
    @Environment(\.dismiss) private var dismiss
    @NeoViewState private var license = "GPL-3.0"
    private func t(_ de: String, _ en: String) -> String { language == "en" ? en : de }
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.2.0" }
    private var licenseText: String {
        guard let root = Bundle.main.resourceURL else { return "" }
        for url in [root.appendingPathComponent("licenses/\(license).txt"), root.appendingPathComponent("\(license).txt")] {
            if let text = try? String(contentsOf: url, encoding: .utf8) { return text }
        }
        return t("Lizenzdatei fehlt.", "License file missing.")
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("PhyxCalc neo").font(.largeTitle.bold())
                    Text(version).foregroundStyle(.secondary)
                    Text(t("Christian Schirm – ursprüngliches PhyxCalc und Textrechner-Konzept.\n\nAlexander Poss (Rössler) – C++-Umsetzung.\n\nRob0xFF – PhyxCalc neo für Mac, iPhone und iPad.", "Christian Schirm – original PhyxCalc and text calculator concept.\n\nAlexander Poss (Rössler) – C++ implementation.\n\nRob0xFF – PhyxCalc neo for Mac, iPhone and iPad."))
                    Text(t("© 2010 Christian Schirm. © 2011 Christian Schirm und Alexander Rössler.\n© 2026 Rob0xFF.\nWeitergabe und Änderungen gemäß GNU GPL 3 oder später.\nOhne Gewährleistung.", "© 2010 Christian Schirm. © 2011 Christian Schirm and Alexander Rössler.\n© 2026 Rob0xFF.\nRedistribution and modification under GNU GPL 3 or later.\nWithout warranty."))
                    Picker(t("Lizenz", "License"), selection: $license) { Text("GPL 3").tag("GPL-3.0"); Text("Boost").tag("BSL-1.0") }.pickerStyle(.segmented)
                    Text(licenseText).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                }.padding(24).frame(maxWidth: 740, alignment: .leading)
            }
            .navigationTitle("Credits")
            .neoInlineTitle()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(t("Fertig", "Done")) { dismiss() } } }
        }
    }
}
