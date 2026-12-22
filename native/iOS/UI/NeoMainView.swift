import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

struct NeoTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String
    init(text: String = "") { self.text = text }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let value = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadInapplicableStringEncoding) }
        text = value
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

@MainActor
struct NeoMainView: View {
    @ObservedObject var store: NeoStore
    @NeoViewState private var showSettings = false
    @NeoViewState private var showCatalog = false
    @NeoViewState private var showUnits = false
    @NeoViewState private var showLatex = false
    @NeoViewState private var showPlots = false
    @NeoViewState private var showCredits = false
    @NeoViewState private var importing = false
    @NeoViewState private var exporting = false
    @NeoViewState private var confirmNew = false
    @NeoViewState private var confirmImport = false
    @NeoViewState private var incoming: (Data, String)?
    @NeoViewState private var pendingUnits = false
    @NeoViewState private var exportDocument = NeoTextDocument()
    private var classic: Bool { store.settings.appearance == "classic" }
    private func t(_ de: String, _ en: String) -> String { store.settings.language == "en" ? en : de }
    private var variables: [String] { names("variables") }
    private var functions: [String] { names("functions") }
    private func names(_ key: String) -> [String] { store.reply.catalog(key).compactMap { $0["name"] as? String ?? $0["symbol"] as? String } }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                HStack(spacing: 0) {
                    workspace
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if geometry.size.width >= 780 && store.settings.overview {
                        Divider()
                        catalog
                            .frame(width: 300)
                            .accessibilityIdentifier("overview-sidebar")
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        documentMenu(wide: geometry.size.width >= 780)
                    }
                }
            }
            .navigationTitle("PhyxCalc neo")
            .neoInlineTitle()
            .sheet(isPresented: $showSettings) { NeoSettingsView(store: store) }
            .sheet(isPresented: $showCatalog, onDismiss: {
                if pendingUnits { pendingUnits = false; showUnits = true }
            }) {
                NavigationStack {
                    catalog
                        .navigationTitle(t("Übersicht", "Overview"))
                        .neoInlineTitle()
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(t("Fertig", "Done")) { showCatalog = false } } }
                }
            }
            .sheet(isPresented: $showUnits) { NeoUnitsView(store: store) }
            .sheet(isPresented: $showCredits) { NeoCreditsView(language: store.settings.language) }
            .sheet(isPresented: $showLatex) {
                NeoLatexView(text: store.fullText, variables: variables, functions: functions, language: store.settings.language)
            }
            .sheet(isPresented: $showPlots) { NeoMobilePlotSheet(store: store) }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText], allowsMultipleSelection: false) { result in
                do {
                    guard let url = try result.get().first else { return }
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let data = try Data(contentsOf: url)
                    Task {
                        do { try await store.importUTF8(data, name: url.deletingPathExtension().lastPathComponent) }
                        catch { store.error = error.localizedDescription }
                    }
                } catch { store.error = error.localizedDescription }
            }
            .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .plainText,
                          defaultFilename: store.currentDocument.name) { result in
                if case .failure(let error) = result { store.error = error.localizedDescription }
            }
            .confirmationDialog(t("Neue Rechnung beginnen?", "Start a new calculation?"), isPresented: $confirmNew, titleVisibility: .visible) {
                Button(t("Neue Rechnung", "New calculation"), role: .destructive) { store.newDocument() }
                Button(t("Abbrechen", "Cancel"), role: .cancel) {}
            } message: { Text(t("Die aktuelle Rechnung wird ersetzt. Du kannst sie vorher als Datei sichern.", "The current calculation will be replaced. You can save it to a file first.")) }
            .confirmationDialog(t("Dokument öffnen?", "Open document?"), isPresented: $confirmImport, titleVisibility: .visible) {
                Button(t("Öffnen", "Open")) {
                    if let incoming { importData(incoming.0, name: incoming.1); self.incoming = nil }
                    else { importing = true }
                }
                Button(t("Abbrechen", "Cancel"), role: .cancel) { incoming = nil }
            } message: { Text(t("Die aktuelle Rechnung wird ersetzt. Du kannst sie vorher als Datei sichern.", "The current calculation will be replaced. You can save it to a file first.")) }
            .onOpenURL { url in
                do {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let data = try Data(contentsOf: url)
                    let name = url.deletingPathExtension().lastPathComponent
                    if store.fullText.isEmpty { importData(data, name: name) }
                    else { incoming = (data, name); confirmImport = true }
                } catch { store.error = error.localizedDescription }
            }
            .alert(t("Vorgang fehlgeschlagen", "Unable to complete operation"), isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("OK") { store.error = nil }
            } message: { Text(store.error ?? "") }
        }
    }

    private func documentMenu(wide: Bool) -> some View {
        Menu {
            Button(t("Übersicht", "Overview"), systemImage: "sidebar.right") {
                if wide { var next = store.settings; next.overview.toggle(); store.updateSettings(next) }
                else { showCatalog = true }
            }
            Divider()
            Button(t("Neue Rechnung", "New calculation"), systemImage: "doc.badge.plus") {
                if store.fullText.isEmpty { store.newDocument() } else { confirmNew = true }
            }
            Button(t("Öffnen …", "Open…"), systemImage: "folder") {
                if store.fullText.isEmpty { importing = true } else { confirmImport = true }
            }
            Button(t("Als Datei sichern …", "Save to file…"), systemImage: "square.and.arrow.up") {
                exportDocument = NeoTextDocument(text: store.fullText); exporting = true
            }
            Divider()
            Button(t("Rückgängig", "Undo"), systemImage: "arrow.uturn.backward") { store.undo() }.disabled(!store.canUndo)
            Button(t("Wiederholen", "Redo"), systemImage: "arrow.uturn.forward") { store.redo() }.disabled(!store.canRedo)
            Button(t("Alles neu berechnen", "Recalculate all"), systemImage: "arrow.clockwise") { store.recalculate() }
            Button(t("Diagramme", "Plots"), systemImage: "chart.xyaxis.line") { showPlots = true }
            Button(t("LaTeX exportieren", "Export LaTeX"), systemImage: "function") { showLatex = true }
            Divider()
            Button(t("Eigene Einheiten", "Custom units"), systemImage: "ruler") { showUnits = true }
            Button(classic ? t("Moderne Ansicht", "Modern view") : t("Klassische Ansicht", "Classic view"), systemImage: "rectangle.on.rectangle") {
                store.setAppearance(classic ? "modern" : "classic")
            }
            Button(t("Einstellungen", "Settings"), systemImage: "slider.horizontal.3") { showSettings = true }
            Button("Credits", systemImage: "info.circle") { showCredits = true }
        } label: { Image(systemName: "ellipsis.circle") }
        .disabled(store.busy)
        .accessibilityLabel(t("Aktionen", "Actions"))
        .accessibilityIdentifier("document-menu")
    }

    @ViewBuilder private var workspace: some View {
        if classic {
            NeoEditor(text: Binding(get: { store.fullText }, set: { store.setTranscript($0) }),
                      selection: $store.selection, classic: true,
                      fontName: store.settings.classicFont, fontSize: store.settings.classicFontSize,
                      language: store.settings.language, isEditable: !store.busy, keyboardAccessory: false) { range, advance in
                store.calculateLine(range, advance: advance)
            }
            .disabled(store.busy)
            .accessibilityIdentifier("classic-editor")
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack {
                    Text(variables.filter { $0 != "#" }.joined(separator: "   "))
                        .font(.caption).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    if store.busy { ProgressView().controlSize(.small) }
                    Button(t("Berechnen", "Calculate")) { store.calculateLine(currentLine(), advance: true) }
                        .disabled(store.busy)
                    Button { insert("\n") } label: { Image(systemName: "return") }
                        .disabled(store.busy)
                        .accessibilityLabel(t("Neue Zeile", "New line"))
                }.padding(.horizontal, 12).padding(.vertical, 8).background(.bar)
            }
        } else {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(Array(store.cards.enumerated()), id: \.offset) { index, card in
                            VStack(alignment: .leading, spacing: 12) {
                                Text(card.input).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                                Text(card.output).font(.system(.title3, design: .rounded, weight: .semibold))
                                    .foregroundStyle(card.hasError ? Color.red : Color.primary).textSelection(.enabled)
                                HStack {
                                    Button(t("Übernehmen", "Reuse")) {
                                        guard !store.busy else { return }
                                        let separator = store.draft.isEmpty || store.draft.hasSuffix("\n") ? "" : "\n"
                                        store.replaceDraft(store.draft + separator + card.input)
                                        store.selection = NSRange(location: (store.draft as NSString).length, length: 0)
                                    }.disabled(store.busy)
                                    Spacer()
                                    Button(t("Kopieren", "Copy")) { NeoPlatform.copy(card.output) }
                                }.font(.caption).buttonStyle(.borderless)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(18)
                            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 20))
                            .id(index)
                        }
                        Color.clear.frame(height: 1).id("end")
                    }.padding(16)
                }
                .neoDismissKeyboard()
                .onChange(of: store.cards.count) { _, _ in withAnimation { reader.scrollTo("end", anchor: .bottom) } }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { composer }
        }
    }

    private var composer: some View {
        VStack(spacing: 8) {
            NeoEditor(text: $store.draft, selection: $store.selection, classic: false,
                      language: store.settings.language, isEditable: !store.busy, keyboardAccessory: false) { _, _ in store.calculate() }
                .frame(height: min(92, max(44, CGFloat(store.draft.components(separatedBy: "\n").count) * 22 + 16)))
                .disabled(store.busy)
                .accessibilityIdentifier("formula-input")
            HStack(spacing: 12) {
                Menu {
                    ForEach(["²", "³", "°", "µ", "Ω", "->", "π", ";"], id: \.self) { symbol in
                        Button(symbol) { insert(symbol) }
                    }
                } label: { Image(systemName: "function") }
                .disabled(store.busy)
                .accessibilityLabel(t("Symbole", "Symbols"))
                Button { insert("\n") } label: { Image(systemName: "return") }
                    .disabled(store.busy)
                    .accessibilityLabel(t("Neue Zeile", "New line"))
                Button { NeoPlatform.dismissKeyboard() } label: { Image(systemName: "keyboard.chevron.compact.down") }
                    .accessibilityLabel(t("Tastatur ausblenden", "Hide keyboard"))
                Spacer(minLength: 4)
                if store.busy { ProgressView().controlSize(.small) }
                Button(t("Berechnen", "Calculate")) { store.calculate() }
                    .buttonStyle(.glassProminent)
                    .disabled(store.busy || store.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("calculate")
            }
        }
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24))
        .padding(.horizontal, 12).padding(.bottom, 8)
    }

    private var catalog: some View {
        NeoCatalogView(reply: store.reply, language: store.settings.language, onInsert: { insert($0); showCatalog = false }, onUnits: {
            if showCatalog { pendingUnits = true; showCatalog = false } else { showUnits = true }
        })
        .disabled(store.busy)
    }
    private func importData(_ data: Data, name: String) {
        Task { do { try await store.importUTF8(data, name: name) } catch { store.error = error.localizedDescription } }
    }
    private func currentLine() -> NSRange {
        let text = store.fullText as NSString
        return text.lineRange(for: NSRange(location: min(store.selection.location, text.length), length: 0))
    }
    private func insert(_ value: String) {
        guard !store.busy else { return }
        if classic { store.insert(value); return }
        let input = store.draft as NSString
        let selected = store.selection
        let start = selected.location == NSNotFound ? input.length : min(selected.location, input.length)
        let range = NSRange(location: start, length: min(selected.length, input.length - start))
        let next = input.replacingCharacters(in: range, with: value)
        let caret = NSRange(location: start + (value as NSString).length, length: 0)
        store.replaceDraft(next); store.selection = caret
    }
}

enum NeoPlatform {
    @MainActor static func copy(_ value: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = value
        #else
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(value, forType: .string)
        #endif
    }
    @MainActor static func dismissKeyboard() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #else
        NSApp.keyWindow?.makeFirstResponder(nil)
        #endif
    }
}

extension View {
    @ViewBuilder func neoLiteralInput() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.never).autocorrectionDisabled()
        #else
        autocorrectionDisabled()
        #endif
    }
    @ViewBuilder func neoInlineTitle() -> some View {
        #if os(iOS)
        navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
    @ViewBuilder func neoDismissKeyboard() -> some View {
        #if os(iOS)
        scrollDismissesKeyboard(.interactively)
        #else
        self
        #endif
    }
}
