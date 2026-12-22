import AppKit
import UniformTypeIdentifiers

@MainActor
private final class PlotAction: NSObject, NSTextFieldDelegate {
    var handler: (NSControl) -> Void
    init(_ handler: @escaping (NSControl) -> Void) { self.handler = handler }
    @objc func invoke(_ sender: NSControl) { handler(sender) }
    func controlTextDidEndEditing(_ notification: Notification) { if let control = notification.object as? NSControl { handler(control) } }
}

@MainActor
private final class PlotExportSurface: NSView {
    let plot: NativePlotView
    let layoutSize: NSSize
    init(plot: NativePlotView, size: NSSize, layoutSize: NSSize) {
        self.plot = plot; self.layoutSize = layoutSize
        super.init(frame:NSRect(origin:.zero,size:size))
        appearance = plot.effectiveAppearance
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        let transform=NSAffineTransform(); transform.scaleX(by:bounds.width/layoutSize.width,yBy:bounds.height/layoutSize.height); transform.concat()
        plot.drawing(size:layoutSize).draw()
        NSGraphicsContext.restoreGraphicsState()
    }
}

@MainActor
@available(macOS 26.0, *)
final class NativePlotWindow: NSWindowController, NSWindowDelegate {
    private static var openWindows: [ObjectIdentifier: NativePlotWindow] = [:]
    let model: NativePlotModel
    let plot = NativePlotView()
    let sectionPicker = NSPopUpButton()
    let inspector = NSScrollView()
    private let inspectorContainer = NSView()
    private let inspectorStack = NSStackView()
    private let status = NSTextField(wrappingLabelWithString: "")
    private var actions: [PlotAction] = []
    private var inspectorWidth: NSLayoutConstraint!
    private var inspectorTrailing: NSLayoutConstraint!
    private var fullWidthTrailing: NSLayoutConstraint!
    private var inspectorVisible = true
    private var selectedCurve = 0
    private var selectedAxis: PlotAxisID = .bottom
    private var exportFormat = "pdf"
    private var onNew: (() -> Void)?

    static func show(reply: EngineReply, onNew: (() -> Void)? = nil) {
        let controller = NativePlotWindow(datasets:reply.catalog("datasets"),decimalSeparator:reply.data["decimalSeparator"] as? String ?? ".",onNew:onNew)
        openWindows[ObjectIdentifier(controller)] = controller
        controller.window?.center(); controller.showWindow(nil); controller.window?.makeKeyAndOrderFront(nil)
    }

    init(datasets: [[String: Any]], decimalSeparator: String = ".", onNew: (() -> Void)? = nil) {
        model = NativePlotModel(datasets:datasets,decimalSeparator:decimalSeparator)
        self.onNew = onNew
        let window=NSWindow(contentRect:NSRect(x:0,y:0,width:1120,height:740),styleMask:[.titled,.closable,.resizable,.miniaturizable],backing:.buffered,defer:false)
        super.init(window:window)
        window.title=L("Diagramm","Plot"); window.contentMinSize=NSSize(width:780,height:500)
        window.isReleasedWhenClosed=false; window.isRestorable=false; window.delegate=self
        plot.model=model
        buildContent()
    }
    required init?(coder: NSCoder) { fatalError() }
    func windowWillClose(_ notification: Notification) { onNew=nil; Self.openWindows.removeValue(forKey:ObjectIdentifier(self)) }

    private func buildContent() {
        let content=BackgroundView(); window?.contentView=content
        func tool(_ title: String, _ symbol: String, _ id: String, _ handler: @escaping () -> Void) -> NSButton {
            let button=ActionButton("",symbol:symbol,action:handler)
            button.toolTip=title; button.setAccessibilityLabel(title); button.identifier=NSUserInterfaceItemIdentifier(id)
            button.widthAnchor.constraint(equalToConstant:34).isActive=true
            return button
        }
        let toolbar=NSStackView(); toolbar.spacing=8; toolbar.orientation = .horizontal
        if onNew != nil { toolbar.addArrangedSubview(tool(L("Neues Diagramm …","New plot…"),"plus","plot-new") { [weak self] in self?.onNew?() }) }
        toolbar.addArrangedSubview(tool(L("Zoom zurück","Previous zoom"),"arrow.uturn.backward","plot-back") { [weak self] in self?.model.zoomBack() })
        toolbar.addArrangedSubview(tool(L("Gesamten Bereich anzeigen","Show full range"),"arrow.up.left.and.arrow.down.right","plot-reset") { [weak self] in self?.model.resetZoom() })
        toolbar.addArrangedSubview(NSView())
        toolbar.addArrangedSubview(tool(L("Kopieren","Copy"),"doc.on.doc","plot-copy") { [weak self] in self?.copyPlot() })
        toolbar.addArrangedSubview(tool(L("Drucken …","Print…"),"printer","plot-print") { [weak self] in self?.printPlot() })
        toolbar.addArrangedSubview(tool(L("Exportieren …","Export…"),"square.and.arrow.up","plot-export") { [weak self] in self?.savePlot() })
        toolbar.addArrangedSubview(tool(L("Optionen ein-/ausblenden","Show/hide options"),"sidebar.right","plot-inspector") { [weak self] in self?.toggleInspector() })
        content.addSubview(toolbar); toolbar.translatesAutoresizingMaskIntoConstraints=false
        let body=NSView(); content.addSubview(body); body.translatesAutoresizingMaskIntoConstraints=false
        body.addSubview(plot); plot.translatesAutoresizingMaskIntoConstraints=false
        body.addSubview(inspectorContainer); inspectorContainer.translatesAutoresizingMaskIntoConstraints=false
        inspectorWidth=inspectorContainer.widthAnchor.constraint(equalToConstant:320)
        inspectorTrailing=plot.trailingAnchor.constraint(equalTo:inspectorContainer.leadingAnchor,constant:-12)
        fullWidthTrailing=plot.trailingAnchor.constraint(equalTo:body.trailingAnchor)
        NSLayoutConstraint.activate([plot.leadingAnchor.constraint(equalTo:body.leadingAnchor),plot.topAnchor.constraint(equalTo:body.topAnchor),plot.bottomAnchor.constraint(equalTo:body.bottomAnchor),inspectorTrailing,plot.widthAnchor.constraint(greaterThanOrEqualToConstant:390),inspectorContainer.trailingAnchor.constraint(equalTo:body.trailingAnchor),inspectorContainer.topAnchor.constraint(equalTo:body.topAnchor),inspectorContainer.bottomAnchor.constraint(equalTo:body.bottomAnchor),inspectorWidth,body.heightAnchor.constraint(greaterThanOrEqualToConstant:380)])
        let glass=NSGlassEffectView(); glass.style = .regular; glass.cornerRadius=18
        inspectorContainer.addSubview(glass); glass.pin(to:inspectorContainer)
        let glassContent=NSView(); glass.contentView=glassContent
        sectionPicker.addItems(withTitles:[L("Kurven","Curves"),L("Achsen","Axes"),L("Darstellung","Appearance"),L("Marker","Marker"),L("Farben","Colors"),L("Export","Export")])
        sectionPicker.target=self; sectionPicker.action=#selector(sectionChanged); sectionPicker.identifier=NSUserInterfaceItemIdentifier("plot-section")
        glassContent.addSubview(sectionPicker); sectionPicker.translatesAutoresizingMaskIntoConstraints=false
        inspector.hasVerticalScroller=true; inspector.drawsBackground=false; inspector.autohidesScrollers=true
        glassContent.addSubview(inspector); inspector.translatesAutoresizingMaskIntoConstraints=false
        NSLayoutConstraint.activate([sectionPicker.topAnchor.constraint(equalTo:glassContent.topAnchor,constant:14),sectionPicker.leadingAnchor.constraint(equalTo:glassContent.leadingAnchor,constant:14),sectionPicker.trailingAnchor.constraint(equalTo:glassContent.trailingAnchor,constant:-14),inspector.topAnchor.constraint(equalTo:sectionPicker.bottomAnchor,constant:12),inspector.leadingAnchor.constraint(equalTo:glassContent.leadingAnchor,constant:8),inspector.trailingAnchor.constraint(equalTo:glassContent.trailingAnchor,constant:-8),inspector.bottomAnchor.constraint(equalTo:glassContent.bottomAnchor,constant:-10)])
        let document=FlippedView(); inspector.documentView=document
        document.translatesAutoresizingMaskIntoConstraints=false
        document.widthAnchor.constraint(equalTo:inspector.contentView.widthAnchor).isActive=true
        inspectorStack.orientation = .vertical; inspectorStack.alignment = .leading; inspectorStack.spacing=12
        document.addSubview(inspectorStack); inspectorStack.pin(to:document,inset:8)
        status.font = .systemFont(ofSize:11); status.textColor = .secondaryLabelColor; status.maximumNumberOfLines=2
        status.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        status.stringValue=L("Zum Vergrößern einen Bereich aufziehen. Doppelklick zeigt alles.","Drag a rectangle to zoom. Double-click shows the full range.")
        content.addSubview(status); status.translatesAutoresizingMaskIntoConstraints=false
        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo:content.topAnchor,constant:16),
            toolbar.leadingAnchor.constraint(equalTo:content.leadingAnchor,constant:16),
            toolbar.trailingAnchor.constraint(equalTo:content.trailingAnchor,constant:-16),
            toolbar.heightAnchor.constraint(equalToConstant:30),
            body.topAnchor.constraint(equalTo:toolbar.bottomAnchor,constant:12),
            body.leadingAnchor.constraint(equalTo:content.leadingAnchor,constant:16),
            body.trailingAnchor.constraint(equalTo:content.trailingAnchor,constant:-16),
            body.bottomAnchor.constraint(equalTo:status.topAnchor,constant:-12),
            status.leadingAnchor.constraint(equalTo:content.leadingAnchor,constant:16),
            status.trailingAnchor.constraint(equalTo:content.trailingAnchor,constant:-16),
            status.bottomAnchor.constraint(equalTo:content.bottomAnchor,constant:-16),
            status.heightAnchor.constraint(equalToConstant:30)
        ])
        plot.statusChanged = { [weak self] text in
            self?.status.stringValue=text.isEmpty ? L("Zum Vergrößern einen Bereich aufziehen. Doppelklick zeigt alles.","Drag a rectangle to zoom. Double-click shows the full range.") : text
        }
        showSection(0)
    }
    private func toggleInspector() {
        inspectorVisible.toggle(); inspectorContainer.isHidden = !inspectorVisible
        // Keep the hidden inspector's internal layout intact. Only the plot's
        // trailing constraint changes, so no zero-width controls or dead space remain.
        inspectorTrailing.isActive=inspectorVisible
        fullWidthTrailing.isActive = !inspectorVisible
    }
    @objc private func sectionChanged() { showSection(sectionPicker.indexOfSelectedItem) }
    func showSection(_ index: Int) {
        sectionPicker.selectItem(at:index)
        window?.makeFirstResponder(nil)
        for view in inspectorStack.arrangedSubviews { inspectorStack.removeArrangedSubview(view); view.removeFromSuperview() }
        actions=[]
        switch index {
        case 0: curveSection()
        case 1: axisSection()
        case 2: appearanceSection()
        case 3: markerSection()
        case 4: colorsSection()
        default: exportSection()
        }
        inspector.contentView.scroll(to:.zero)
    }
    private func add(_ view: NSView) {
        inspectorStack.addArrangedSubview(view)
        view.widthAnchor.constraint(equalTo:inspectorStack.widthAnchor).isActive=true
    }
    private func heading(_ text: String) { add(label(text,size:13,weight:.semibold)) }
    private func note(_ text: String) {
        let view=NSTextField(wrappingLabelWithString:text); view.font = .systemFont(ofSize:11); view.textColor = .secondaryLabelColor
        view.setContentCompressionResistancePriority(.defaultLow,for:.horizontal); add(view)
    }
    private func bind(_ control: NSControl, _ handler: @escaping (NSControl) -> Void) {
        let action=PlotAction(handler); actions.append(action); control.target=action; control.action=#selector(PlotAction.invoke(_:))
        if let text=control as? NSTextField { text.delegate=action }
    }
    @discardableResult private func checkbox(_ title: String, _ value: Bool, id: String, _ handler: @escaping (Bool) -> Void) -> NSButton {
        let control=NSButton(checkboxWithTitle:title,target:nil,action:nil); control.state=value ? .on : .off; control.identifier=NSUserInterfaceItemIdentifier(id)
        bind(control) { handler(($0 as! NSButton).state == .on) }; add(control); return control
    }
    @discardableResult private func popup(_ title: String, _ names: [String], selected: Int, id: String, _ handler: @escaping (Int) -> Void) -> NSPopUpButton {
        let control=NSPopUpButton(); control.addItems(withTitles:names); control.selectItem(at:selected); control.identifier=NSUserInterfaceItemIdentifier(id); control.setAccessibilityLabel(title)
        control.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        bind(control) { handler(($0 as! NSPopUpButton).indexOfSelectedItem) }; fieldRow(title,control); return control
    }
    @discardableResult private func text(_ title: String, _ value: String, id: String, _ handler: ((String) -> Void)? = nil) -> NSTextField {
        let control=NSTextField(string:value); control.identifier=NSUserInterfaceItemIdentifier(id); control.setAccessibilityLabel(title)
        control.setContentCompressionResistancePriority(.defaultLow,for:.horizontal); control.heightAnchor.constraint(greaterThanOrEqualToConstant:25).isActive=true
        if let handler { bind(control) { handler(($0 as! NSTextField).stringValue) } }
        fieldRow(title,control); return control
    }
    private func fieldRow(_ title: String, _ control: NSView) {
        let stack=NSStackView(views:[label(title,size:11),control]); stack.orientation = .vertical; stack.alignment = .leading; stack.spacing=4
        control.widthAnchor.constraint(equalTo:stack.widthAnchor).isActive=true; add(stack)
    }
    private func number(_ text: String) -> Double? {
        let stripped=text.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
        guard let result=Double(stripped),result.isFinite else { return nil }; return result
    }
    private func invalid(_ message: String) {
        let alert=NSAlert(); alert.messageText=L("Ungültige Diagrammeinstellung","Invalid plot setting"); alert.informativeText=message
        if let window { alert.beginSheetModal(for:window) } else { alert.runModal() }
    }
    private func numberField(_ title: String, _ value: Double, id: String, range: ClosedRange<Double>? = nil, _ handler: @escaping (Double) -> Void) {
        text(title,model.editable(value),id:id) { [weak self] string in
            guard let self,let value=self.number(string),range?.contains(value) ?? true else {
                self?.invalid(L("Bitte eine endliche Zahl im zulässigen Bereich eingeben.","Enter a finite number within the allowed range.")); return
            }
            handler(value)
        }
    }

    private func curveSection() {
        guard !model.curves.isEmpty else { note(L("Keine Kurven im Diagramm.","No curves in this plot.")); return }
        selectedCurve=min(selectedCurve,model.curves.count-1)
        popup(L("Kurve","Curve"),model.curves.map(\.name),selected:selectedCurve,id:"plot-curve-picker") { [weak self] index in self?.selectedCurve=index; self?.showSection(0) }
        let curve=model.curves[selectedCurve]
        checkbox(L("Anzeigen","Visible"),curve.visible,id:"plot-curve-visible") { [weak self,weak curve] value in curve?.visible=value; self?.model.changed(resetZoom:true) }
        text(L("Name","Name"),curve.name,id:"plot-curve-name") { [weak self,weak curve] value in curve?.name=value; self?.model.changed() }
        popup(L("X-Achse","X axis"),[L("Unten","Bottom"),L("Oben","Top")],selected:curve.xAxis == .bottom ? 0:1,id:"plot-curve-x") { [weak self,weak curve] value in
            guard let self,let curve else { return }; curve.xAxis=value == 0 ? .bottom:.top
            if curve.logarithmic { self.model.axes[curve.xAxis]?.logarithmic=true }; self.model.changed(resetZoom:true)
        }
        popup(L("Y-Achse","Y axis"),[L("Links","Left"),L("Rechts","Right")],selected:curve.yAxis == .left ? 0:1,id:"plot-curve-y") { [weak self,weak curve] value in curve?.yAxis=value == 0 ? .left:.right; self?.model.changed(resetZoom:true) }
        colorField(L("Kurvenfarbe","Curve color"),color:curve.color,id:"plot-curve-color",reset:nil) { [weak self,weak curve] color in curve?.color=color; self?.model.changed() }
        popup(L("Linie","Line"),[L("Durchgezogen","Solid"),L("Gestrichelt","Dashed"),L("Gepunktet","Dotted"),L("Nur Punkte","Points only")],selected:curve.lineStyle,id:"plot-curve-style") { [weak self,weak curve] value in curve?.lineStyle=value; self?.model.changed() }
        popup(L("Punktsymbol","Point symbol"),Self.symbolNames,selected:curve.symbol,id:"plot-curve-symbol") { [weak self,weak curve] value in curve?.symbol=value; self?.model.changed() }
        numberField(L("Symbolgröße (pt)","Symbol size (pt)"),curve.symbolSize,id:"plot-curve-size",range:1...50) { [weak self,weak curve] value in curve?.symbolSize=value; self?.model.changed() }
        add(ActionButton(L("Aus Diagramm entfernen","Remove from plot"),symbol:"minus") { [weak self,weak curve] in
            guard let self,let curve else { return }; self.model.curves.removeAll { $0 === curve }; self.model.changed(resetZoom:true); self.showSection(0)
        })
    }
    private func axisSection() {
        popup(L("Achse","Axis"),PlotAxisID.allCases.map(\.title),selected:selectedAxis.rawValue,id:"plot-axis-picker") { [weak self] value in self?.selectedAxis=PlotAxisID(rawValue:value)!; self?.showSection(1) }
        let id=selectedAxis, options=model.axes[id]!
        checkbox(L("Achsentitel anzeigen","Show axis title"),options.titleEnabled,id:"plot-axis-title-on") { [weak self] value in self?.model.axes[id]?.titleEnabled=value; self?.model.changed() }
        let title=text(L("Titel","Title"),options.title,id:"plot-axis-title")
        title.placeholderString=model.axisTitle(id)
        let auto=checkbox(L("Automatischer Bereich","Automatic range"),options.automatic,id:"plot-axis-auto") { _ in }
        let logarithmic=checkbox(L("Logarithmische Skala","Logarithmic scale"),options.logarithmic,id:"plot-axis-log") { _ in }
        let inverted=checkbox(L("Achse umkehren","Invert axis"),options.inverted,id:"plot-axis-invert") { _ in }
        let scale=model.scale(id)
        let low=text(L("Minimum","Minimum"),model.editable(options.automatic ? scale?.range.lower ?? options.minimum : options.minimum),id:"plot-axis-min")
        let high=text(L("Maximum","Maximum"),model.editable(options.automatic ? scale?.range.upper ?? options.maximum : options.maximum),id:"plot-axis-max")
        let step=text(L("Teilung (0 = automatisch)","Tick interval (0 = automatic)"),model.editable(options.step),id:"plot-axis-step")
        low.isEnabled = !options.automatic; high.isEnabled = !options.automatic; step.isEnabled = !options.automatic
        bind(auto) { control in let enabled=(control as! NSButton).state != .on; low.isEnabled=enabled; high.isEnabled=enabled; step.isEnabled=enabled }
        note(L("Logarithmische Achsen benötigen positive Werte. Die Teilung wird dann in Zehnerpotenzen angegeben.","Logarithmic axes require positive values. Their tick interval is measured in powers of ten."))
        add(ActionButton(L("Achse übernehmen","Apply axis")) { [weak self] in
            guard let self else { return }
            let automatic=auto.state == .on, log=logarithmic.state == .on
            guard let increment=self.number(step.stringValue), increment >= 0 else { self.invalid(L("Die Teilung muss mindestens 0 sein.","The tick interval must be at least 0.")); return }
            var next=self.model.axes[id]!
            if !automatic {
                guard let min=self.number(low.stringValue),let max=self.number(high.stringValue),max > min, !log || min > 0 else { self.invalid(L("Maximum muss größer als Minimum sein. Bei logarithmischer Skala muss Minimum größer als 0 sein.","Maximum must exceed minimum. A logarithmic minimum must be greater than 0.")); return }
                next.minimum=min; next.maximum=max
            }
            next.automatic=automatic; next.logarithmic=log; next.inverted=inverted.state == .on; next.step=increment; next.title=title.stringValue
            self.model.axes[id]=next; self.model.changed(resetZoom:true); self.showSection(1)
        })
    }
    private func appearanceSection() {
        checkbox(L("Titel anzeigen","Show title"),model.titleEnabled,id:"plot-title-on") { [weak self] value in self?.model.titleEnabled=value; self?.model.changed() }
        text(L("Titel","Title"),model.title,id:"plot-title") { [weak self] value in self?.model.title=value; self?.model.changed() }
        checkbox(L("Legende anzeigen","Show legend"),model.legendEnabled,id:"plot-legend-on") { [weak self] value in self?.model.legendEnabled=value; self?.model.changed() }
        popup(L("Position","Position"),[L("Links","Left"),L("Rechts","Right"),L("Unten","Bottom"),L("Oben","Top")],selected:model.legendPosition,id:"plot-legend-position") { [weak self] value in self?.model.legendPosition=value; self?.model.changed() }
        heading(L("Raster","Grid"))
        checkbox(L("Raster anzeigen","Show grid"),model.gridEnabled,id:"plot-grid-on") { [weak self] value in self?.model.gridEnabled=value; self?.model.changed() }
        checkbox(L("X-Hauptraster","X major grid"),model.majorX,id:"plot-grid-x") { [weak self] value in self?.model.majorX=value; self?.model.changed() }
        checkbox(L("Y-Hauptraster","Y major grid"),model.majorY,id:"plot-grid-y") { [weak self] value in self?.model.majorY=value; self?.model.changed() }
        checkbox(L("X-Nebenraster","X minor grid"),model.minorX,id:"plot-grid-minor-x") { [weak self] value in self?.model.minorX=value; self?.model.changed() }
        checkbox(L("Y-Nebenraster","Y minor grid"),model.minorY,id:"plot-grid-minor-y") { [weak self] value in self?.model.minorY=value; self?.model.changed() }
        numberField(L("Linienbreite (pt)","Line width (pt)"),model.lineWidth,id:"plot-line-width",range:0.25...20) { [weak self] value in self?.model.lineWidth=value; self?.model.changed() }
    }
    static var symbolNames: [String] { [L("Kein Symbol","No symbol"),L("Kreis","Circle"),L("Quadrat","Square"),L("Raute","Diamond"),L("Dreieck","Triangle"),L("Dreieck nach unten","Triangle down"),L("Dreieck nach oben","Triangle up"),L("Dreieck nach links","Triangle left"),L("Dreieck nach rechts","Triangle right"),L("Kreuz","Cross"),L("Diagonalkreuz","Diagonal cross"),L("Waagerechte Linie","Horizontal line"),L("Senkrechte Linie","Vertical line"),L("Stern 1","Star 1"),L("Stern 2","Star 2"),L("Sechseck","Hexagon")] }
    private func markerSection() {
        checkbox(L("Marker anzeigen","Show marker"),model.marker.visible,id:"plot-marker-on") { [weak self] value in self?.model.marker.visible=value; self?.model.changed() }
        note(L("Position auf den Achsen X unten und Y links.","Position on the bottom X and left Y axes."))
        numberField("X",model.marker.x,id:"plot-marker-x") { [weak self] value in self?.model.marker.x=value; self?.model.changed() }
        numberField("Y",model.marker.y,id:"plot-marker-y") { [weak self] value in self?.model.marker.y=value; self?.model.changed() }
        popup(L("Linie","Line"),[L("Keine","None"),L("Waagerecht","Horizontal"),L("Senkrecht","Vertical"),L("Kreuz","Cross")],selected:model.marker.line,id:"plot-marker-line") { [weak self] value in self?.model.marker.line=value; self?.model.changed() }
        popup(L("Symbol","Symbol"),Self.symbolNames,selected:model.marker.symbol,id:"plot-marker-symbol") { [weak self] value in self?.model.marker.symbol=value; self?.model.changed() }
        numberField(L("Symbolgröße (pt)","Symbol size (pt)"),model.marker.size,id:"plot-marker-size",range:1...100) { [weak self] value in self?.model.marker.size=value; self?.model.changed() }
    }
    private func colorField(_ title: String, color: NSColor, id: String, reset: (() -> Void)?, _ handler: @escaping (NSColor) -> Void) {
        let well=NSColorWell(); well.color=color; well.colorWellStyle = .minimal; well.identifier=NSUserInterfaceItemIdentifier(id); well.setAccessibilityLabel(title)
        well.widthAnchor.constraint(equalToConstant:42).isActive=true; well.heightAnchor.constraint(equalToConstant:26).isActive=true
        bind(well) { handler(($0 as! NSColorWell).color) }
        let row=NSStackView(views:[label(title,size:12),NSView(),well]); row.orientation = .horizontal
        if let reset { let button=ActionButton("",symbol:"arrow.counterclockwise",action:reset); button.toolTip=L("Standardfarbe","Default color"); button.setAccessibilityLabel(button.toolTip); row.addArrangedSubview(button) }
        add(row)
    }
    private func colorsSection() {
        let colors=[("background",L("Hintergrund","Background")),("canvas",L("Zeichenfläche","Canvas")),("ticks",L("Achsenstriche","Axis ticks")),("font",L("Beschriftung","Labels")),("grid",L("Hauptraster","Major grid")),("minorGrid",L("Nebenraster","Minor grid")),("markerLine",L("Markerlinie","Marker line")),("markerSymbol",L("Markersymbol","Marker symbol"))]
        for (key,title) in colors {
            colorField(title,color:model.color(key),id:"plot-color-"+key,reset:{ [weak self] in self?.model.colors.removeValue(forKey:key); self?.model.changed(); self?.showSection(4) }) { [weak self] value in self?.model.colors[key]=value; self?.model.changed() }
        }
        add(ActionButton(L("Kurvenfarben neu verteilen","Shuffle curve colors")) { [weak self] in
            guard let self else { return }; for (index,curve) in self.model.curves.enumerated() { curve.color=NSColor(calibratedHue:(Double(index)*0.618+Double.random(in:0...1)).truncatingRemainder(dividingBy:1),saturation:0.72,brightness:self.plot.effectiveAppearance.bestMatch(from:[.darkAqua,.aqua]) == .darkAqua ? 0.95:0.67,alpha:1) }; self.model.changed()
        })
        add(ActionButton(L("Alle Standardfarben","Reset all colors")) { [weak self] in self?.model.colors=[:]; self?.model.changed(); self?.showSection(4) })
    }
    private func exportSection() {
        let formats=["PDF","SVG","PS","EPS","PNG","JPEG","TIFF"]
        popup(L("Format","Format"),formats,selected:formats.map { $0.lowercased() }.firstIndex(of:exportFormat) ?? 0,id:"plot-export-format") { [weak self] index in self?.exportFormat=formats[index].lowercased() }
        let size=model.exportSize
        let width=text(L("Breite (px)","Width (px)"),String(Int(size.width)),id:"plot-export-width")
        let height=text(L("Höhe (px)","Height (px)"),String(Int(size.height)),id:"plot-export-height")
        let dpiX=text(L("Auflösung X (dpi)","Resolution X (dpi)"),model.editable(size.dpiX),id:"plot-export-dpi-x")
        let dpiY=text(L("Auflösung Y (dpi)","Resolution Y (dpi)"),model.editable(size.dpiY),id:"plot-export-dpi-y")
        let mmWidth=text(L("Breite (mm)","Width (mm)"),model.editable(size.millimeters.width),id:"plot-export-mm-width")
        let mmHeight=text(L("Höhe (mm)","Height (mm)"),model.editable(size.millimeters.height),id:"plot-export-mm-height")
        let apply: (Bool) -> Void = { [weak self] millimeters in
            guard let self else { return }
            guard let w=self.number(width.stringValue),let h=self.number(height.stringValue),let dx=self.number(dpiX.stringValue),let dy=self.number(dpiY.stringValue),dx > 0,dy > 0 else { self.invalid(L("Größe und Auflösung müssen positive Zahlen sein.","Size and resolution must be positive numbers.")); return }
            var next=PlotExportSize(width:w.rounded(),height:h.rounded(),dpiX:dx,dpiY:dy)
            if millimeters {
                guard let mw=self.number(mmWidth.stringValue),let mh=self.number(mmHeight.stringValue),mw > 0,mh > 0 else { self.invalid(L("Breite und Höhe müssen größer als 0 sein.","Width and height must exceed 0.")); return }
                next.setMillimeters(NSSize(width:mw,height:mh))
            }
            guard next.valid else { self.invalid(L("Der Export ist zu groß oder zu klein. Erlaubt sind 1–16.384 Pixel je Seite und insgesamt bis zu 64 Millionen Pixel.","The export is too large or too small. Use 1–16,384 pixels per side and up to 64 million pixels in total.")); return }
            self.model.exportSize=next; self.showSection(5)
        }
        add(ActionButton(L("Pixelgröße übernehmen","Apply pixel size")) { [weak self] in guard self != nil else { return }; apply(false) })
        add(ActionButton(L("Millimetergröße übernehmen","Apply millimeter size")) { [weak self] in guard self != nil else { return }; apply(true) })
        add(ActionButton(L("Aktuelle Größe","Current size")) { [weak self] in
            guard let self else { return }; let scale=self.window?.backingScaleFactor ?? 1
            self.model.exportSize=PlotExportSize(width:self.plot.bounds.width*scale,height:self.plot.bounds.height*scale,dpiX:72*scale,dpiY:72*scale); self.showSection(5)
        })
        add(ActionButton(L("Exportieren …","Export…"),symbol:"square.and.arrow.up") { [weak self] in self?.savePlot() })
    }

    private func layoutSize(for size: NSSize) -> NSSize {
        let scale=max(1, max(720/size.width,480/size.height))
        return NSSize(width:size.width*scale,height:size.height*scale)
    }
    func exportData(format: String) throws -> Data {
        guard model.exportSize.valid else { throw NativeError.message(L("Ungültige Exportgröße.","Invalid export size.")) }
        let size=model.exportSize, logical=layoutSize(for:size.points)
        let surface=PlotExportSurface(plot:plot,size:size.points,layoutSize:logical)
        defer { plot.needsDisplay=true }
        var data: Data?
        plot.effectiveAppearance.performAsCurrentDrawingAppearance {
            if format == "pdf" { data=surface.dataWithPDF(inside:surface.bounds); return }
            if format == "eps" || format == "ps" {
                // AppKit/Quartz supplies all vector drawing and embedded fonts.
                // PS differs from EPS only in its document wrapper/page device.
                let eps=surface.dataWithEPS(inside:surface.bounds)
                guard var source=String(data:eps,encoding:.utf8),source.hasPrefix("%!PS-Adobe-") else { return }
                source=source.replacingOccurrences(of:"%%Creator: (Unknown)",with:"%%Creator: (PhyxCalc neo)")
                    .replacingOccurrences(of:"%%Title: (Unknown)",with:"%%Title: (PhyxCalc neo)")
                if format == "ps" {
                    source=source.replacingOccurrences(of:"%!PS-Adobe-3.0 EPSF-3.0",with:"%!PS-Adobe-3.0")
                    let page=String(format:"<< /PageSize [%.10g %.10g] >> setpagedevice",size.points.width,size.points.height)
                    source=source.replacingOccurrences(of:"%%Page: 1 1",with:"%%BeginSetup\n\(page)\n%%EndSetup\n%%Page: 1 1")
                }
                data=Data(source.utf8); return
            }
            if format == "svg" {
                var svg=String(decoding:plot.drawing(size:logical).svg(size:logical),as:UTF8.self)
                let old=String(format:"width=\"%.8gpt\" height=\"%.8gpt\"",logical.width,logical.height)
                let new=String(format:"width=\"%.8gpt\" height=\"%.8gpt\"",size.points.width,size.points.height)
                svg=svg.replacingOccurrences(of:old,with:new); data=Data(svg.utf8); return
            }
            guard let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(size.width),pixelsHigh:Int(size.height),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),let context=NSGraphicsContext(bitmapImageRep:bitmap) else { return }
            bitmap.size=size.points
            NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current=context
            let transform=NSAffineTransform(); transform.scaleX(by:size.width/logical.width,yBy:size.height/logical.height); transform.concat()
            plot.drawing(size:logical).draw(); context.flushGraphics(); NSGraphicsContext.restoreGraphicsState()
            let type: NSBitmapImageRep.FileType = format == "jpeg" ? .jpeg : format == "tiff" ? .tiff:.png
            data=bitmap.representation(using:type,properties:format == "jpeg" ? [.compressionFactor:0.95]:[:])
        }
        guard let data else { throw NativeError.message(L("Diagramm konnte nicht exportiert werden.","The plot could not be exported.")) }
        return data
    }
    private func savePlot() {
        window?.makeFirstResponder(nil)
        let panel=NSSavePanel(); let type: UTType = exportFormat == "svg" ? .svg : exportFormat == "png" ? .png : exportFormat == "jpeg" ? .jpeg : exportFormat == "tiff" ? .tiff : (exportFormat == "ps" || exportFormat == "eps") ? UTType(filenameExtension:exportFormat) ?? .data:.pdf
        panel.allowedContentTypes=[type]; panel.nameFieldStringValue="PhyxCalc neo.\(exportFormat)"
        guard let window else { return }
        panel.beginSheetModal(for:window) { [weak self] response in
            guard response == .OK,let self,let url=panel.url else { return }
            do { try self.exportData(format:self.exportFormat).write(to:url,options:.atomic) } catch { showError(error,for:window) }
        }
    }
    private func copyPlot() {
        do {
            let png=try exportData(format:"png"),pdf=try exportData(format:"pdf")
            NSPasteboard.general.clearContents(); NSPasteboard.general.setData(png,forType:.png); NSPasteboard.general.setData(pdf,forType:.pdf)
        } catch { showError(error,for:window) }
    }
    private func printPlot() {
        let size=model.exportSize.points
        let surface=PlotExportSurface(plot:plot,size:size,layoutSize:layoutSize(for:size))
        let info=NSPrintInfo.shared.copy() as! NSPrintInfo; info.orientation = .landscape; info.horizontalPagination = .fit; info.verticalPagination = .fit
        let operation=NSPrintOperation(view:surface,printInfo:info); operation.jobTitle=model.title.isEmpty ? "PhyxCalc neo":model.title
        operation.run(); plot.needsDisplay=true
    }
}
