import SwiftUI

@MainActor
struct NeoMobilePlotSheet: View {
    @ObservedObject var store: NeoStore
    @Environment(\.dismiss) private var dismiss
    @NeoViewState private var creating = false
    @NeoViewState private var expression = "sin(x)"
    @NeoViewState private var variable = "x"
    @NeoViewState private var from = "0"
    @NeoViewState private var to = "10"
    @NeoViewState private var step = ""
    @NeoViewState private var logarithmic = false
    @NeoViewState private var creationError: String?
    private func t(_ de: String, _ en: String) -> String { store.settings.language == "en" ? en : de }
    private var datasets: [[String: Any]] { store.reply.catalog("datasets") }
    private var source: String {
        "\(logarithmic ? "datalog" : "data")([\(expression)];\(variable);\(from);\(to)\(step.isEmpty ? "" : ";" + step))"
    }
    var body: some View {
        Group {
            if datasets.isEmpty { builder }
            else {
                NeoPlotView(datasets: datasets, language: store.settings.language,
                            decimalSeparator: store.reply.data["decimalSeparator"] as? String ?? ",")
                    .safeAreaInset(edge: .bottom) {
                        Button { creating = true } label: { Label(t("Datensatz hinzufügen", "Add dataset"), systemImage: "plus") }
                            .buttonStyle(.glass).padding(.bottom, 8)
                    }
            }
        }
        .sheet(isPresented: $creating) { builder }
    }
    private var builder: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(t("Ausdruck", "Expression"), text: $expression).neoLiteralInput()
                    TextField(t("Variable", "Variable"), text: $variable).neoLiteralInput()
                }
                Section(t("Bereich", "Range")) {
                    TextField(t("Start", "Start"), text: $from).neoLiteralInput()
                    TextField(t("Ende", "End"), text: $to).neoLiteralInput()
                    TextField(logarithmic ? t("Schritte (optional)", "Steps (optional)") : t("Schrittweite (optional)", "Step size (optional)"), text: $step).neoLiteralInput()
                    Toggle(t("Logarithmische Abtastung", "Logarithmic sampling"), isOn: $logarithmic)
                        .onChange(of: logarithmic) { _, enabled in if enabled && from == "0" { from = "1" } }
                }
                Section {
                    Text(source).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    if store.busy { ProgressView() }
                    if let error = creationError ?? store.error { Text(error).foregroundStyle(.red) }
                }
            }
            .navigationTitle(t("Diagramm erstellen", "Create plot"))
            .neoInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(t("Abbrechen", "Cancel")) { if datasets.isEmpty { dismiss() } else { creating = false } }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(t("Erstellen", "Create")) {
                        Task {
                            creationError = nil
                            let before = datasets.count
                            await store.calculateExpressionAsync(source)
                            if datasets.count > before { creating = false }
                            else {
                                creationError = store.reply.events.compactMap { event in
                                    event["kind"] as? String == "error" ? event["text"] as? String : nil
                                }.joined(separator: "\n")
                                if creationError?.isEmpty != false {
                                    creationError = t("Der Datensatz konnte nicht erstellt werden. Bitte Ausdruck und Bereich prüfen.", "The dataset could not be created. Check the expression and range.")
                                }
                            }
                        }
                    }.disabled(store.busy || expression.isEmpty || variable.isEmpty || from.isEmpty || to.isEmpty)
                }
            }
        }
    }
}
