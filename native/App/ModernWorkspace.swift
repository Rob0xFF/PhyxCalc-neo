import AppKit

final class FormulaTextView: NSTextView {
    private let editingUndo = UndoManager()
    override var undoManager: UndoManager? { editingUndo }
    var submit: (() -> Void)?
    var changed: (() -> Void)?
    override func keyDown(with event: NSEvent) {
        if (event.keyCode == 36 || event.keyCode == 76) && !event.modifierFlags.contains(.shift) {
            submit?(); return
        }
        super.keyDown(with: event)
    }
    override func didChangeText() { super.didChangeText(); changed?() }
}

@available(macOS 26.0, *)
final class ModernWorkspace: BackgroundView {
    let input = FormulaTextView()
    private let history = NSStackView()
    private let scroll = NSScrollView()
    private let inputScroll = NSScrollView()
    private let glass = NSGlassEffectView()
    private let count = label("", size: 12)
    private let section = label("", size: 14, weight: .semibold)
    private let inputTitle = label("", size: 12, weight: .semibold)
    private let hint = label("", size: 11)
    private var inputHeight: NSLayoutConstraint!
    private var calculate: ActionButton!
    private var symbols: [ActionButton] = []
    private var cards: [CalculationCard] = []
    var onCalculate: (() -> Void)?
    var onDraftChange: ((String) -> Void)?
    var onReuse: ((String) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        section.stringValue = L("Rechnungen", "Calculations")
        count.textColor = .secondaryLabelColor
        hint.textColor = .secondaryLabelColor
        let title = NSStackView(views: [section, NSView(), count])
        title.orientation = .horizontal
        title.translatesAutoresizingMaskIntoConstraints = false
        addSubview(title)
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        let document = FlippedView()
        history.orientation = .vertical
        history.alignment = .leading
        history.spacing = 14
        document.addSubview(history)
        history.pin(to: document)
        scroll.documentView = document
        document.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor)])
        addSubview(scroll); scroll.translatesAutoresizingMaskIntoConstraints = false

        glass.style = .regular; glass.cornerRadius = 22
        if #available(macOS 27.0, *) { glass.effectIsInteractive = true }
        let content = NSView()
        let stack = NSStackView()
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 9
        content.addSubview(stack); stack.pin(to: content, inset: 16)
        inputTitle.stringValue = L("Ausdruck", "Expression")
        stack.addArrangedSubview(inputTitle)
        input.isRichText = false
        input.font = .monospacedSystemFont(ofSize: 15, weight: .regular)
        input.textContainerInset = NSSize(width: 8, height: 8)
        input.isAutomaticQuoteSubstitutionEnabled = false
        input.isAutomaticDashSubstitutionEnabled = false
        input.isAutomaticTextReplacementEnabled = false
        input.isAutomaticSpellingCorrectionEnabled = false
        input.isContinuousSpellCheckingEnabled = false
        input.isGrammarCheckingEnabled = false
        input.allowsUndo = true
        input.drawsBackground = false
        input.textColor = .labelColor
        input.minSize = NSSize(width: 0, height: 58)
        input.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        input.isVerticallyResizable = true; input.isHorizontallyResizable = false
        input.autoresizingMask = [.width]
        input.textContainer?.widthTracksTextView = true
        inputScroll.documentView = input
        inputScroll.hasVerticalScroller = true
        inputScroll.autohidesScrollers = true
        inputScroll.drawsBackground = false
        inputScroll.borderType = .noBorder
        inputScroll.wantsLayer = true
        inputScroll.layer?.cornerRadius = 10
        inputScroll.layer?.borderWidth = 0.5
        stack.addArrangedSubview(inputScroll)
        inputHeight = inputScroll.heightAnchor.constraint(equalToConstant: 58)
        NSLayoutConstraint.activate([inputHeight, inputScroll.widthAnchor.constraint(equalTo: stack.widthAnchor)])
        input.submit = { [weak self] in self?.onCalculate?() }
        input.changed = { [weak self] in
            guard let self else { return }
            self.resizeInput(); self.onDraftChange?(self.input.string)
        }
        input.setAccessibilityLabel(L("Ausdruck eingeben", "Enter expression"))
        let row = NSStackView(); row.orientation = .horizontal; row.spacing = 3
        for text in ["²", "³", "°", "µ", "Ω", "→"] {
            let button = ActionButton(text) { [weak self] in
                guard let self else { return }
                self.input.insertText(text == "→" ? "->" : text, replacementRange: self.input.selectedRange())
                self.window?.makeFirstResponder(self.input)
            }
            button.bezelStyle = .inline; button.controlSize = .small
            button.widthAnchor.constraint(equalToConstant: 23).isActive = true
            row.addArrangedSubview(button); symbols.append(button)
        }
        let spacer = NSView(); spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        row.addArrangedSubview(spacer)
        calculate = ActionButton(L("Berechnen", "Calculate")) { [weak self] in self?.onCalculate?() }
        calculate.bezelColor = .controlAccentColor
        calculate.contentTintColor = .white
        row.addArrangedSubview(calculate)
        stack.addArrangedSubview(row)
        row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        hint.stringValue = L("Enter berechnet · Umschalt+Enter neue Zeile", "Return calculates · Shift+Return inserts a line")
        hint.lineBreakMode = .byWordWrapping; hint.maximumNumberOfLines = 2
        stack.addArrangedSubview(hint)
        hint.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        glass.contentView = content
        addSubview(glass); glass.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            title.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22),
            title.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            scroll.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 16),
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22),
            scroll.bottomAnchor.constraint(equalTo: glass.topAnchor, constant: -18),
            glass.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            glass.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),
            glass.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -18),
            content.widthAnchor.constraint(equalTo: glass.widthAnchor),
            content.heightAnchor.constraint(equalTo: glass.heightAnchor)
        ])
        updateAppearance()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); updateAppearance() }
    private func updateAppearance() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            inputScroll.layer?.borderColor = NSColor.separatorColor.cgColor
        }
    }
    func resizeInput() {
        guard let manager = input.layoutManager, let container = input.textContainer else { return }
        manager.ensureLayout(for: container)
        inputHeight.constant = min(128, max(58, manager.usedRect(for: container).height + 16))
    }
    func setDraft(_ text: String) {
        if input.string != text {
            input.breakUndoCoalescing()
            input.string = text
            input.undoManager?.removeAllActions()
        }
        resizeInput()
    }
    func setBusy(_ busy: Bool) { calculate.isEnabled = !busy; input.isEditable = !busy; symbols.forEach { $0.isEnabled = !busy } }
    func updateLanguage() {
        section.stringValue = L("Rechnungen", "Calculations")
        inputTitle.stringValue = L("Ausdruck", "Expression")
        calculate.title = L("Berechnen", "Calculate")
        hint.stringValue = L("Enter berechnet · Umschalt+Enter neue Zeile", "Return calculates · Shift+Return inserts a line")
        input.setAccessibilityLabel(L("Ausdruck eingeben", "Enter expression"))
        display(cards)
    }
    func display(_ entries: [CalculationCard]) {
        cards = entries
        history.arrangedSubviews.forEach { history.removeArrangedSubview($0); $0.removeFromSuperview() }
        count.stringValue = entries.isEmpty ? "" : String(entries.count)
        for entry in entries {
            let card = NSBox(); card.boxType = .custom; card.titlePosition = .noTitle
            card.borderWidth = 0.5; card.cornerRadius = 14
            card.borderColor = .separatorColor; card.fillColor = .controlBackgroundColor
            card.contentViewMargins = NSSize(width: 18, height: 16)
            let body = NSStackView(); body.orientation = .vertical; body.alignment = .leading; body.spacing = 12
            let expression = NSTextField(wrappingLabelWithString: entry.input)
            expression.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
            expression.textColor = .secondaryLabelColor; expression.isSelectable = true
            body.addArrangedSubview(expression)
            let result = NSTextField(wrappingLabelWithString: entry.output)
            result.font = .systemFont(ofSize: entry.hasError ? 14 : 22, weight: entry.hasError ? .regular : .semibold)
            result.textColor = entry.hasError ? .systemRed : .labelColor
            result.isSelectable = true
            body.addArrangedSubview(result)
            let row = NSStackView(); row.orientation = .horizontal
            let reuse = ActionButton(L("Übernehmen", "Use expression")) { [weak self] in self?.onReuse?(entry.input) }
            let copy = ActionButton(L("Kopieren", "Copy")) { copyText(entry.output) }
            for button in [reuse, copy] { button.bezelStyle = .inline; button.controlSize = .small }
            row.addArrangedSubview(reuse); row.addArrangedSubview(NSView()); row.addArrangedSubview(copy)
            body.addArrangedSubview(row)
            card.contentView = body
            for item in [expression, result, row] { item.widthAnchor.constraint(equalTo: body.widthAnchor).isActive = true }
            history.addArrangedSubview(card)
            card.widthAnchor.constraint(equalTo: history.widthAnchor).isActive = true
        }
        history.layoutSubtreeIfNeeded()
        scroll.contentView.scroll(to: NSPoint(x: 0, y: max(0, history.bounds.height - scroll.contentSize.height)))
        scroll.reflectScrolledClipView(scroll.contentView)
    }
}

final class CatalogView: BackgroundView, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    private let tabs = NSSegmentedControl()
    private let search = NSSearchField()
    private let table = NSTableView()
    private var all: [String: [[String: Any]]] = [:]
    private var rows: [[String: Any]] = []
    private var lastTableWidth: CGFloat = 0
    private let keys = ["variables", "units", "constants", "functions"]
    var onInsert: ((String) -> Void)?
    var onUnits: (() -> Void)?
    private var unitsButton: ActionButton!
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        let stack = NSStackView(); stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 12
        addSubview(stack); stack.pin(to: self, inset: 14)
        tabs.segmentCount = 4; tabs.selectedSegment = 0; tabs.trackingMode = .selectOne
        tabs.target = self; tabs.action = #selector(filter)
        tabs.segmentStyle = .rounded; tabs.controlSize = .small
        stack.addArrangedSubview(tabs)
        search.delegate = self; stack.addArrangedSubview(search)
        for (id, width) in [("name", CGFloat(110)), ("value", CGFloat(140)), ("unit", CGFloat(70))] {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(id)); column.width = width; column.minWidth = 50
            table.addTableColumn(column)
        }
        table.dataSource = self; table.delegate = self
        table.usesAlternatingRowBackgroundColors = true
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.rowHeight = 26; table.target = self; table.doubleAction = #selector(insertSelection)
        let scroller = NSScrollView(); scroller.documentView = table
        scroller.hasVerticalScroller = true; scroller.hasHorizontalScroller = true; scroller.autohidesScrollers = true
        stack.addArrangedSubview(scroller)
        unitsButton = ActionButton(L("Eigene Einheiten …", "Custom units…"), symbol: "plus") { [weak self] in self?.onUnits?() }
        stack.addArrangedSubview(unitsButton)
        for view in stack.arrangedSubviews { view.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true }
        updateLanguage()
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        let width = table.enclosingScrollView?.contentSize.width ?? 0
        if width > 0 && abs(lastTableWidth - width) > 0.5 {
            lastTableWidth = width
            table.sizeToFit()
        }
    }
    func updateLanguage() {
        for (i, title) in [L("Variablen", "Variables"), L("Einheiten", "Units"), L("Konstanten", "Constants"), L("Funktionen", "Functions")].enumerated() { tabs.setLabel(title, forSegment: i) }
        search.placeholderString = L("Suchen", "Search")
        for (i, title) in [L("Name", "Name"), L("Wert", "Value"), L("Einheit", "Unit")].enumerated() { table.tableColumns[i].title = title }
        unitsButton.title = L("Eigene Einheiten …", "Custom units…")
    }
    func update(_ reply: EngineReply) {
        for key in keys {
            all[key] = reply.catalog(key).filter { key != "variables" || ($0["symbol"] as? String ?? $0["name"] as? String) != "#" }
        }
        filter()
    }
    func controlTextDidChange(_ obj: Notification) { filter() }
    @objc private func filter() {
        let query = search.stringValue.lowercased()
        rows = (all[keys[max(0, tabs.selectedSegment)]] ?? []).filter { row in
            query.isEmpty || row.values.contains { String(describing: $0).lowercased().contains(query) }
        }
        table.reloadData()
    }
    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let entry = rows[row]; let key = tableColumn?.identifier.rawValue ?? "name"
        let value: String
        if key == "name" { value = entry["symbol"] as? String ?? entry["name"] as? String ?? "" }
        else if key == "value" { value = entry["value"] as? String ?? entry["definition"] as? String ?? entry["factor"] as? String ?? "" }
        else { value = entry["unit"] as? String ?? entry["dimension"] as? String ?? "" }
        let view = label(value); view.toolTip = value; return view
    }
    @objc private func insertSelection() {
        guard table.clickedRow >= 0, table.clickedRow < rows.count else { return }
        let row = rows[table.clickedRow]
        onInsert?(row["symbol"] as? String ?? row["name"] as? String ?? "")
    }
}
