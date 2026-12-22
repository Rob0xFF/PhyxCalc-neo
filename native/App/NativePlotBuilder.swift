import AppKit

@MainActor
@available(macOS 26.0, *)
final class NativePlotBuilder: NSWindowController, NSWindowDelegate, NSTextFieldDelegate {
    private static var openBuilders: [ObjectIdentifier: NativePlotBuilder] = [:]

    private let expression = NSTextField(string: "sin(x)")
    private let variable = NSTextField(string: "x")
    private let start = NSTextField(string: "0")
    private let stop = NSTextField(string: "10")
    private let step = NSTextField(string: "")
    private let stepLabel = NSTextField(labelWithString: "")
    private let preview = NSTextField(wrappingLabelWithString: "")
    private let distribution = NSSegmentedControl(labels: [], trackingMode: .selectOne, target: nil, action: nil)
    private var onCreate: ((String) -> Void)?
    private var startWasEdited = false

    static func show(parent: NSWindow?, onCreate: @escaping (String) -> Void) {
        let builder = NativePlotBuilder(onCreate: onCreate)
        openBuilders[ObjectIdentifier(builder)] = builder
        guard let window = builder.window else { return }
        if let parent, parent.sheetParent == nil, parent.attachedSheet == nil {
            parent.beginSheet(window)
        } else {
            window.center()
            builder.showWindow(nil)
            window.makeKeyAndOrderFront(nil)
        }
        window.makeFirstResponder(builder.expression)
    }

    private init(onCreate: @escaping (String) -> Void) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 440),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        super.init(window: window)
        self.onCreate = onCreate
        window.title = L("Diagramm erstellen", "Create plot")
        window.contentMinSize = NSSize(width: 480, height: 420)
        window.isReleasedWhenClosed = false
        window.delegate = self
        buildContent()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func buildContent() {
        let content = BackgroundView()
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 18
        content.addSubview(stack)
        stack.pin(to: content, inset: 24)
        window?.contentView = content

        distribution.segmentCount = 2
        distribution.setLabel(L("Linear", "Linear"), forSegment: 0)
        distribution.setLabel(L("Logarithmisch", "Logarithmic"), forSegment: 1)
        distribution.selectedSegment = 0
        distribution.target = self
        distribution.action = #selector(distributionChanged)
        distribution.setAccessibilityLabel(L("Abstände der Stützstellen", "Sample spacing"))
        stack.addArrangedSubview(distribution)

        let fields: [(NSTextField, String)] = [
            (expression, L("Ausdruck", "Expression")),
            (variable, L("Variable", "Variable")),
            (start, L("Von", "From")),
            (stop, L("Bis", "To")),
            (step, L("Schrittweite", "Step size"))
        ]
        for (field, title) in fields {
            field.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
            field.textColor = .textColor
            field.backgroundColor = .textBackgroundColor
            field.delegate = self
            field.setAccessibilityLabel(title)
            field.identifier = NSUserInterfaceItemIdentifier("plot-" + [expression, variable, start, stop, step].firstIndex(of: field)!.description)
            field.heightAnchor.constraint(greaterThanOrEqualToConstant: 26).isActive = true
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        expression.placeholderString = "sin(x)"
        variable.placeholderString = "x"
        step.placeholderString = L("Optional, z. B. 0,1", "Optional, e.g. 0.1")
        let rows: [[NSView]] = [
            [label(L("Ausdruck", "Expression")), expression],
            [label(L("Variable", "Variable")), variable],
            [label(L("Von", "From")), start],
            [label(L("Bis", "To")), stop],
            [stepLabel, step]
        ]
        let grid = NSGridView(views: rows)
        grid.rowSpacing = 12
        grid.columnSpacing = 20
        grid.column(at: 0).xPlacement = .leading
        grid.column(at: 1).xPlacement = .fill
        stack.addArrangedSubview(grid)
        grid.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        preview.isSelectable = true
        preview.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        preview.textColor = .secondaryLabelColor
        preview.lineBreakMode = .byCharWrapping
        preview.maximumNumberOfLines = 3
        preview.setAccessibilityLabel(L("Ausdruck für das Diagramm", "Plot expression"))
        preview.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        stack.addArrangedSubview(preview)
        preview.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        preview.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        stack.addArrangedSubview(NSView())

        let cancel = ActionButton(L("Abbrechen", "Cancel")) { [weak self] in self?.dismiss() }
        cancel.keyEquivalent = "\u{1b}"
        let create = ActionButton(L("Erstellen", "Create")) { [weak self] in self?.createPlot() }
        create.keyEquivalent = "\r"
        let actions = NSStackView(views: [NSView(), cancel, create])
        actions.orientation = .horizontal
        actions.spacing = 10
        stack.addArrangedSubview(actions)
        actions.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        expression.nextKeyView = variable
        variable.nextKeyView = start
        start.nextKeyView = stop
        stop.nextKeyView = step
        step.nextKeyView = create
        updatePreview()
    }

    @objc private func distributionChanged() {
        // A logarithmic range cannot start at zero. Replace only the untouched
        // conventional default; all user formulas and unit expressions survive.
        if distribution.selectedSegment == 1 && !startWasEdited && start.stringValue == "0" { start.stringValue = "1" }
        step.placeholderString = distribution.selectedSegment == 1
            ? L("Optional, z. B. 100", "Optional, e.g. 100")
            : L("Optional, z. B. 0,1", "Optional, e.g. 0.1")
        updatePreview()
    }

    func controlTextDidChange(_ notification: Notification) {
        if notification.object as? NSTextField === start { startWasEdited = true }
        updatePreview()
    }

    private func text(_ field: NSTextField) -> String {
        field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func command() -> String {
        let function = distribution.selectedSegment == 1 ? "datalog" : "data"
        let increment = text(step)
        return "\(function)([\(text(expression))];\(text(variable));\(text(start));\(text(stop))\(increment.isEmpty ? "" : ";" + increment))"
    }

    private func updatePreview() {
        stepLabel.stringValue = distribution.selectedSegment == 1 ? L("Schritte", "Steps") : L("Schrittweite", "Step size")
        step.setAccessibilityLabel(stepLabel.stringValue)
        preview.stringValue = command()
    }

    private func createPlot() {
        guard [expression, variable, start, stop].allSatisfy({ !text($0).isEmpty }) else {
            let alert = NSAlert()
            alert.messageText = L("Bitte vervollständige die Angaben.", "Please complete the fields.")
            alert.informativeText = L("Ausdruck, Variable, Anfang und Ende werden benötigt.", "Expression, variable, start and end are required.")
            alert.addButton(withTitle: L("OK", "OK"))
            if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
            return
        }
        let expression = command()
        let callback = onCreate
        onCreate = nil
        dismiss()
        callback?(expression)
    }

    private func dismiss() {
        guard let window else { return }
        if let parent = window.sheetParent { parent.endSheet(window) }
        window.close()
    }

    func windowWillClose(_ notification: Notification) {
        onCreate = nil
        Self.openBuilders.removeValue(forKey: ObjectIdentifier(self))
    }
}
