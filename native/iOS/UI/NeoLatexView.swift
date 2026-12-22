import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// Uses the desktop formatter unchanged. Only platform-native editing, sharing
/// and file selection are supplied by this view.
@MainActor
struct NeoLatexView: View {
    let language: String
    @NeoViewState private var code: String
    @NeoViewState private var selection = NSRange(location: 0, length: 0)
    @NeoViewState private var complete = false
    @NeoViewState private var exporting = false
    @NeoViewState private var document = NeoLatexDocument(text: "")
    @NeoViewState private var shareItem: NeoLatexShareItem?
    @NeoViewState private var error: String?
    @NeoViewState private var copied = false
    @Environment(\.dismiss) private var dismiss

    init(text: String, variables: [String] = [], functions: [String] = [], language: String = "de") {
        self.language = language
        _code = State(initialValue: NativeLatexFormatter.format(text, variables: variables, functions: functions))
    }
    private func l(_ de: String, _ en: String) -> String { language == "en" ? en : de }
    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Toggle(l("Vollständiges Dokument", "Complete document"), isOn: Binding(get: { complete }, set: { value in setComplete(value) }))
                    .padding(.horizontal)
                NeoEditor(text: $code, selection: $selection, fontSize: 13, language: language,
                          keyboardAccessory: false, calculatesOnReturn: false, onCalculate: { _, _ in })
                    .background(.background, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(.secondary.opacity(0.2)))
                    .padding(.horizontal)
                    .accessibilityLabel(l("LaTeX-Code", "LaTeX code"))
                Text(l("Formeln benötigen amsmath. Vollständige Dokumente mit LuaLaTeX oder XeLaTeX setzen.",
                       "Formulas require amsmath. Typeset complete documents with LuaLaTeX or XeLaTeX."))
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal)
                HStack {
                    Button { copy() } label: { Label(copied ? l("Kopiert", "Copied") : l("Kopieren", "Copy"), systemImage: copied ? "checkmark" : "doc.on.doc") }
                    Spacer()
                    Button { share() } label: { Label(l("Teilen", "Share"), systemImage: "square.and.arrow.up") }
                    Button { document = NeoLatexDocument(text: code); exporting = true } label: { Label(l("Sichern", "Save"), systemImage: "square.and.arrow.down") }
                }.buttonStyle(.bordered).padding([.horizontal, .bottom])
            }
            .padding(.top, 12)
            .navigationTitle(l("LaTeX exportieren", "Export LaTeX"))
            .toolbarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(l("Fertig", "Done")) { dismiss() } } }
            .onChange(of: code) { _, value in complete = NativeLatexFormatter.fragment(fromDocument: value) != nil; copied = false }
            .fileExporter(isPresented: $exporting, document: document, contentType: NeoLatexDocument.type, defaultFilename: "PhyxCalc neo.tex") {
                if case .failure(let failure) = $0 { error = failure.localizedDescription }
            }
            .sheet(item: $shareItem) { NeoLatexShareSheet(url: $0.url) }
            .alert(l("Export nicht möglich", "Unable to export"), isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }
    private func setComplete(_ enabled: Bool) {
        if enabled { code = NativeLatexFormatter.document(code) }
        else { code = NativeLatexFormatter.fragment(fromDocument: code) ?? code }
        complete = enabled; selection = NSRange(location: 0, length: 0)
    }
    private func copy() {
        #if os(iOS)
        UIPasteboard.general.string = code
        #else
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(code, forType: .string)
        #endif
        copied = true
    }
    private func share() {
        do {
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent("PhyxCalcNeo-LaTeX-" + UUID().uuidString)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent("PhyxCalc neo.tex")
            try code.write(to: url, atomically: true, encoding: .utf8)
            shareItem = NeoLatexShareItem(url: url)
        } catch { self.error = error.localizedDescription }
    }
}

private struct NeoLatexDocument: FileDocument {
    static var type: UTType { UTType(filenameExtension: "tex") ?? .plainText }
    static var readableContentTypes: [UTType] { [type, .plainText] }
    var text: String
    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws { text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self) }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(text.utf8)) }
}
private struct NeoLatexShareItem: Identifiable { let id = UUID(); let url: URL }
#if os(iOS)
private struct NeoLatexShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#else
private struct NeoLatexShareSheet: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    var body: some View { VStack(spacing: 20) { ShareLink(item: url); Button("OK") { dismiss() } }.padding(30) }
}
#endif
