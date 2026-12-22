import AppKit

/// Explicit --ui-check coverage; never runs during ordinary application use.
@MainActor
@available(macOS 26.0, *)
enum NativePlotChecks {
    static func run(check: (Bool, String) -> Void, capture: (NSView, String) -> Void, directory: URL) async throws {
        let oldLanguage=Preferences.shared.settings.language
        defer { Preferences.shared.settings.language=oldLanguage }
        func dataset(_ name: String, multiplier: Double, logarithmic: Bool = false) -> [String: Any] {
            ["name":name,"units":["s","m"],"logarithmic":logarithmic,"points":(1...80).map { i in ["x":String(Double(i)/8),"y":String((sin(Double(i)/8)+2)*multiplier)] }]
        }
        let data=[dataset("sin(x) + 2",multiplier:1),dataset("10 · (sin(x) + 2)",multiplier:10),dataset("100 · (sin(x) + 2)",multiplier:100,logarithmic:true)]
        func descendants(_ view: NSView) -> [NSView] { [view]+view.subviews.flatMap(descendants) }
        func control(_ content: NSView, _ id: String) -> NSControl? { descendants(content).first { $0.identifier?.rawValue == id } as? NSControl }
        func act(_ control: NSControl?) { if let control,let action=control.action { NSApp.sendAction(action,to:control.target,from:control) } }
        func toggle(_ content: NSView, _ id: String, _ on: Bool) {
            guard let button=control(content,id) as? NSButton else { check(false,"plot control exists: \(id)"); return }
            button.state=on ? .on:.off; act(button)
        }
        func select(_ content: NSView, _ id: String, _ index: Int) {
            guard let popup=control(content,id) as? NSPopUpButton else { check(false,"plot control exists: \(id)"); return }
            popup.selectItem(at:index); act(popup)
        }
        func edit(_ content: NSView, _ id: String, _ value: String) {
            guard let field=control(content,id) as? NSTextField else { check(false,"plot control exists: \(id)"); return }
            field.stringValue=value; act(field)
        }
        func button(_ content: NSView, _ title: String) -> NSButton? { descendants(content).compactMap { $0 as? NSButton }.first { $0.title == title } }
        for language in ["de","en"] {
            Preferences.shared.settings.language=language
            let controller=NativePlotWindow(datasets:data,decimalSeparator:language == "de" ? ",":".")
            guard let window=controller.window,let content=window.contentView else { check(false,"plot window exists"); continue }
            controller.showWindow(nil); window.makeKeyAndOrderFront(nil)
            defer { window.close() }
            check(controller.model.curves.count == 3,"\(language): multiple curves load together")
            check(controller.model.axes[.bottom]?.logarithmic == true,"\(language): logarithmic dataset sets X log scale")
            toggle(content,"plot-curve-visible",false)
            check(!controller.model.curves[0].visible,"\(language): actual visibility checkbox hides curve")
            toggle(content,"plot-curve-visible",true)
            edit(content,"plot-curve-name",language == "de" ? "Erste Kurve":"First curve")
            check(controller.model.curves[0].name.contains(language == "de" ? "Erste":"First"),"\(language): actual name field renames curve")
            select(content,"plot-curve-picker",1)
            select(content,"plot-curve-y",1)
            select(content,"plot-curve-x",1)
            select(content,"plot-curve-style",1)
            select(content,"plot-curve-symbol",3)
            check(controller.model.curves[1].xAxis == .top && controller.model.curves[1].yAxis == .right,"\(language): actual axis popups assign top/right axes")
            check(controller.model.curves[1].lineStyle == 1 && controller.model.curves[1].symbol == 3,"\(language): actual curve style and symbols update")
            controller.showSection(1)
            select(content,"plot-axis-picker",PlotAxisID.top.rawValue)
            toggle(content,"plot-axis-auto",false)
            toggle(content,"plot-axis-invert",true)
            edit(content,"plot-axis-min","0")
            edit(content,"plot-axis-max","12")
            edit(content,"plot-axis-step","2")
            button(content,L("Achse übernehmen","Apply axis"))?.performClick(nil)
            check(controller.model.axes[.top]?.minimum == 0 && controller.model.axes[.top]?.maximum == 12 && controller.model.axes[.top]?.inverted == true,"\(language): manual/inverted axis applied through inspector")
            edit(content,"plot-axis-min","1000001")
            edit(content,"plot-axis-max","1000002")
            button(content,L("Achse übernehmen","Apply axis"))?.performClick(nil)
            let minimum=(control(content,"plot-axis-min") as? NSTextField)?.stringValue
            let maximum=(control(content,"plot-axis-max") as? NSTextField)?.stringValue
            check(minimum == "1000001" && maximum == "1000002","\(language): nearby large axis bounds remain distinct when fields reload")
            edit(content,"plot-axis-min","0"); edit(content,"plot-axis-max","12")
            button(content,L("Achse übernehmen","Apply axis"))?.performClick(nil)
            controller.showSection(2)
            toggle(content,"plot-title-on",true)
            edit(content,"plot-title",L("Drei Kurven – vier Achsen","Three curves – four axes"))
            toggle(content,"plot-grid-minor-x",true)
            toggle(content,"plot-grid-minor-y",true)
            check(controller.model.titleEnabled && controller.model.minorX && controller.model.minorY,"\(language): title and minor grid controls work")
            controller.showSection(3)
            toggle(content,"plot-marker-on",true)
            edit(content,"plot-marker-x","2,5")
            edit(content,"plot-marker-y","2")
            select(content,"plot-marker-symbol",15)
            check(controller.model.marker.visible && controller.model.marker.x == 2.5 && controller.model.marker.symbol == 15,"\(language): marker controls accept decimal comma and all symbol options")
            edit(content,"plot-marker-x","0")
            _ = controller.plot.drawing(size:controller.plot.bounds.size)
            check(controller.plot.warnings.contains { $0.contains("Marker:") },"\(language): invalid logarithmic marker position gives an explicit warning")
            edit(content,"plot-marker-x","2,5")
            for dark in [false,true] {
                window.appearance=NSAppearance(named:dark ? .darkAqua:.aqua)
                window.setContentSize(NSSize(width:1120,height:740))
                for section in 0...5 {
                    controller.showSection(section)
                    content.layoutSubtreeIfNeeded(); controller.plot.displayIfNeeded()
                    try await Task.sleep(nanoseconds:40_000_000)
                    let name="plot-options-\(language)-\(dark ? "dark":"light")-\(section)"
                    check(controller.plot.bounds.width >= 390 && controller.plot.bounds.height >= content.bounds.height-120,"\(name): plot fills available window height without unused space")
                    check(controller.inspector.contentView.bounds.width > 240,"\(name): inspector controls retain usable width")
                    for view in descendants(controller.inspector.documentView!).compactMap({ $0 as? NSControl }) where !view.isHiddenOrHasHiddenAncestor {
                        let frame=view.convert(view.bounds,to:controller.inspector.documentView)
                        check(frame.minX >= -1 && frame.maxX <= controller.inspector.documentView!.bounds.width+1,"\(name): \(view.identifier?.rawValue ?? "control") fits horizontally")
                    }
                    capture(content,name)
                }
                controller.showSection(1)
                window.setContentSize(NSSize(width:780,height:500)); content.layoutSubtreeIfNeeded()
                try await Task.sleep(nanoseconds:40_000_000)
                check(controller.plot.bounds.width >= 390,"\(language): narrow plot fits alongside inspector")
                capture(content,"plot-options-\(language)-\(dark ? "dark":"light")-narrow")
                window.setContentSize(NSSize(width:1120,height:740)); content.layoutSubtreeIfNeeded()
            }
            let inspectorWidth=controller.plot.bounds.width
            (control(content,"plot-inspector") as? NSButton)?.performClick(nil)
            content.layoutSubtreeIfNeeded()
            check(controller.plot.bounds.width >= inspectorWidth+330,"\(language): hiding inspector gives all its width to the plot")
            capture(content,"plot-options-\(language)-inspector-hidden")
            (control(content,"plot-inspector") as? NSButton)?.performClick(nil)
            content.layoutSubtreeIfNeeded()
            check(abs(controller.plot.bounds.width-inspectorWidth)<1,"\(language): showing inspector restores original plot width")
            _ = controller.plot.drawing(size:controller.plot.bounds.size)
            let area=controller.plot.plotArea
            let before=controller.model.scale(.bottom)!.range
            controller.model.zoom(to:area.insetBy(dx:area.width/4,dy:area.height/4),in:area)
            check(controller.model.zoomHistory.count == 1 && controller.model.scale(.bottom)!.range != before,"\(language): rectangle zoom narrows all active axes")
            controller.model.zoomBack()
            check(controller.model.scale(.bottom)!.range == before,"\(language): previous zoom restores axis range")
            controller.model.exportSize=PlotExportSize(width:900,height:600,dpiX:150,dpiY:120)
            for format in ["pdf","svg","ps","eps","png","jpeg","tiff"] {
                let data=try controller.exportData(format:format)
                try data.write(to:directory.appendingPathComponent("plot-native-\(language).\(format)"),options:.atomic)
                check(data.count > 500,"\(language): nonempty native \(format) export")
                if format == "pdf" {
                    let pdf=CGPDFDocument(CGDataProvider(data:data as CFData)!)
                    let bounds=pdf?.page(at:1)?.getBoxRect(.mediaBox)
                    check(pdf?.numberOfPages == 1 && abs((bounds?.width ?? 0)-432) < 0.1 && abs((bounds?.height ?? 0)-360) < 0.1,"\(language): PDF physical size honors independent X/Y DPI")
                } else if format == "ps" || format == "eps" {
                    let source=String(decoding:data,as:UTF8.self)
                    check(source.hasPrefix(format == "eps" ? "%!PS-Adobe-3.0 EPSF-3.0\n":"%!PS-Adobe-3.0\n"),"\(language): native \(format) has the correct PostScript header")
                    check(source.contains("%%BoundingBox: 0 0 432 360"),"\(language): \(format) physical bounds honor independent X/Y DPI")
                    check(format != "ps" || source.contains("/PageSize [432 360]"),"\(language): PostScript page device uses the requested physical size")
                } else if format == "svg" {
                    check(XMLParser(data:data).parse(),"\(language): native SVG is well-formed XML")
                    let source=String(decoding:data,as:UTF8.self)
                    check(source.contains("<path") && source.contains("<text") && !source.contains("<image"),"\(language): SVG exports vector curves and labels")
                } else {
                    let bitmap=NSBitmapImageRep(data:data)
                    check(bitmap?.pixelsWide == 900 && bitmap?.pixelsHigh == 600,"\(language): \(format) preserves requested pixel dimensions")
                }
            }
            controller.model.exportSize=PlotExportSize(width:300,height:200,dpiX:96,dpiY:96)
            let small=try controller.exportData(format:"pdf")
            check(CGPDFDocument(CGDataProvider(data:small as CFData)!)?.page(at:1)?.getBoxRect(.mediaBox).width == 225,"\(language): small original-size exports remain supported")
            controller.showSection(0)
            let count=controller.model.curves.count
            button(content,L("Aus Diagramm entfernen","Remove from plot"))?.performClick(nil)
            check(controller.model.curves.count == count-1,"\(language): remove action removes only the selected plot curve")
        }
        let extreme=NativePlotView(frame:NSRect(x:0,y:0,width:720,height:480))
        extreme.dataset=["name":"extreme","points":[["x":"1","y":"1e4000"]]]
        _ = extreme.drawing(size:extreme.bounds.size)
        check(extreme.model.curves[0].points.isEmpty && !extreme.warnings.isEmpty,"out-of-range real values omit the complete curve and report a warning")
        let symbols=(1...15).map { NativePlotView.symbol($0,at:.zero,size:8).elementCount }
        check(symbols.allSatisfy { $0 > 0 },"all fifteen marker shapes produce vector geometry")
    }
}
