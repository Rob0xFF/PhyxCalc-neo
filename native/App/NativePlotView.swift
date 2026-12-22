import AppKit

@MainActor
struct PlotDrawing {
    struct Stroke {
        var path: NSBezierPath
        var color: NSColor
        var fill = false
        var width = 1.0
        var dash: [CGFloat] = []
        var clip: NSRect? = nil
    }
    struct Text {
        var value: String
        var rect: NSRect
        var size = 11.0
        var color: NSColor = .labelColor
        var alignment: NSTextAlignment = .center
        var rotation = 0.0
        var bold = false
    }
    var strokes: [Stroke] = []
    var texts: [Text] = []
    mutating func line(_ a: NSPoint, _ b: NSPoint, color: NSColor, width: Double = 1, dash: [CGFloat] = []) {
        let path = NSBezierPath(); path.move(to: a); path.line(to: b)
        strokes.append(Stroke(path: path, color: color, width: width, dash: dash))
    }
    mutating func rect(_ rect: NSRect, color: NSColor) { strokes.append(Stroke(path: NSBezierPath(rect: rect), color: color, fill: true)) }
    func draw() {
        for stroke in strokes {
            NSGraphicsContext.saveGraphicsState()
            stroke.clip?.clip()
            stroke.color.set()
            stroke.path.lineWidth = stroke.width
            stroke.path.setLineDash(stroke.dash, count: stroke.dash.count, phase: 0)
            if stroke.fill { stroke.path.fill() } else { stroke.path.stroke() }
            NSGraphicsContext.restoreGraphicsState()
        }
        for text in texts {
            NSGraphicsContext.saveGraphicsState()
            if text.rotation != 0 {
                let transform = AffineTransform(translationByX: text.rect.midX, byY: text.rect.midY)
                let affine = NSAffineTransform(transform: transform); affine.rotate(byDegrees: text.rotation); affine.translateX(by: -text.rect.midX, yBy: -text.rect.midY); affine.concat()
            }
            let style = NSMutableParagraphStyle(); style.alignment = text.alignment; style.lineBreakMode = .byTruncatingTail
            (text.value as NSString).draw(in: text.rect, withAttributes: [
                .font: NSFont.systemFont(ofSize: text.size, weight: text.bold ? .semibold : .regular),
                .foregroundColor: text.color, .paragraphStyle: style
            ])
            NSGraphicsContext.restoreGraphicsState()
        }
    }
    func svg(size: NSSize) -> Data {
        func n(_ value: CGFloat) -> String { String(format: "%.8g", Double(value)) }
        func escaped(_ value: String) -> String { value.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;") }
        func color(_ value: NSColor) -> (String, String) {
            let c = value.usingColorSpace(.sRGB) ?? .black
            return (String(format: "#%02x%02x%02x", Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded())), n(c.alphaComponent))
        }
        var output = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(n(size.width))pt\" height=\"\(n(size.height))pt\" viewBox=\"0 0 \(n(size.width)) \(n(size.height))\"><title>PhyxCalc neo</title>"
        for (index, stroke) in strokes.enumerated() {
            var d = ""
            var points = [NSPoint](repeating: .zero, count: 3)
            for i in 0..<stroke.path.elementCount {
                let type = stroke.path.element(at: i, associatedPoints: &points)
                func p(_ i: Int) -> String { "\(n(points[i].x)) \(n(size.height - points[i].y))" }
                switch type {
                case .moveTo: d += "M\(p(0)) "
                case .lineTo: d += "L\(p(0)) "
                case .curveTo, .cubicCurveTo: d += "C\(p(0)) \(p(1)) \(p(2)) "
                case .quadraticCurveTo: d += "Q\(p(0)) \(p(1)) "
                case .closePath: d += "Z "
                @unknown default: break
                }
            }
            let c = color(stroke.color)
            var clip = ""
            if let rect = stroke.clip {
                output += "<defs><clipPath id=\"c\(index)\"><rect x=\"\(n(rect.minX))\" y=\"\(n(size.height - rect.maxY))\" width=\"\(n(rect.width))\" height=\"\(n(rect.height))\"/></clipPath></defs>"
                clip = " clip-path=\"url(#c\(index))\""
            }
            let dash = stroke.dash.isEmpty ? "" : " stroke-dasharray=\"\(stroke.dash.map(n).joined(separator: " "))\""
            output += "<path d=\"\(d)\" \(stroke.fill ? "fill" : "stroke")=\"\(c.0)\" opacity=\"\(c.1)\"\(stroke.fill ? "" : " fill=\"none\" stroke-width=\"\(n(stroke.width))\"")\(dash)\(clip)/>"
        }
        for text in texts {
            let c = color(text.color)
            let x = text.alignment == .left ? text.rect.minX : text.alignment == .right ? text.rect.maxX : text.rect.midX
            let anchor = text.alignment == .left ? "start" : text.alignment == .right ? "end" : "middle"
            let y = size.height - text.rect.maxY + text.size
            let rotation = text.rotation == 0 ? "" : " transform=\"rotate(\(n(-text.rotation)) \(n(text.rect.midX)) \(n(size.height - text.rect.midY)))\""
            // Match the native single-line clipping without rasterising the SVG.
            let clip = "t\(output.utf8.count)"
            output += "<defs><clipPath id=\"\(clip)\"><rect x=\"\(n(text.rect.minX))\" y=\"\(n(size.height - text.rect.maxY))\" width=\"\(n(text.rect.width))\" height=\"\(n(text.rect.height))\"/></clipPath></defs>"
            output += "<g\(rotation)><text x=\"\(n(x))\" y=\"\(n(y))\" text-anchor=\"\(anchor)\" font-family=\"Helvetica,Arial,sans-serif\" font-size=\"\(n(text.size))\" font-weight=\"\(text.bold ? "600" : "400")\" fill=\"\(c.0)\" opacity=\"\(c.1)\" clip-path=\"url(#\(clip))\">\(escaped(text.value))</text></g>"
        }
        return Data((output + "</svg>\n").utf8)
    }
}

@MainActor
final class NativePlotView: NSView {
    var model = NativePlotModel() { didSet { installModel() } }
    var decimalSeparator: String { get { model.decimalSeparator } set { model.decimalSeparator = newValue; needsDisplay = true } }
    var dataset: [String: Any] {
        get { model.curves.first?.raw ?? [:] }
        set { model = NativePlotModel(datasets: [newValue], decimalSeparator: decimalSeparator) }
    }
    var statusChanged: ((String) -> Void)?
    private var dragStart: NSPoint?
    private var dragEnd: NSPoint?
    private var hover: NSPoint?
    private var tracking: NSTrackingArea?
    private(set) var plotArea = NSRect.zero
    private(set) var warnings: [String] = []
    override var acceptsFirstResponder: Bool { true }
    override init(frame frameRect: NSRect) { super.init(frame: frameRect); installModel(); setAccessibilityRole(.image); setAccessibilityLabel(L("Diagramm", "Plot")) }
    required init?(coder: NSCoder) { super.init(coder: coder); installModel() }
    private func installModel() { model.onChange = { [weak self] in self?.needsDisplay = true }; needsDisplay = true }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); needsDisplay = true }

    static func symbol(_ kind: Int, at p: NSPoint, size: Double) -> NSBezierPath {
        let path = NSBezierPath(), r = CGFloat(size / 2)
        func polygon(_ count: Int, rotation: Double = 0, inner: Double? = nil) {
            let total = inner == nil ? count : count * 2
            for i in 0..<total {
                let angle = Double(i) * 2 * .pi / Double(total) + rotation
                let radius = r * CGFloat(i % 2 == 1 ? inner ?? 1 : 1)
                let point = NSPoint(x: p.x + cos(angle) * radius, y: p.y + sin(angle) * radius)
                if i == 0 { path.move(to: point) } else { path.line(to: point) }
            }
            path.close()
        }
        func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) { path.move(to: NSPoint(x: p.x + x1 * r, y: p.y + y1 * r)); path.line(to: NSPoint(x: p.x + x2 * r, y: p.y + y2 * r)) }
        switch kind {
        case 1: path.appendOval(in: NSRect(x: p.x-r, y: p.y-r, width: 2*r, height: 2*r))
        case 2: path.appendRect(NSRect(x: p.x-r, y: p.y-r, width: 2*r, height: 2*r))
        case 3: polygon(4)
        case 4, 6: polygon(3, rotation: .pi / 2)
        case 5: polygon(3, rotation: -.pi / 2)
        case 7: polygon(3, rotation: .pi)
        case 8: polygon(3)
        case 9: line(-1,0,1,0); line(0,-1,0,1)
        case 10: line(-1,-1,1,1); line(-1,1,1,-1)
        case 11: line(-1,0,1,0)
        case 12: line(0,-1,0,1)
        case 13: line(-1,0,1,0); line(0,-1,0,1); line(-0.7,-0.7,0.7,0.7); line(-0.7,0.7,0.7,-0.7)
        case 14: polygon(6, rotation: .pi/2, inner: 0.45)
        case 15: polygon(6)
        default: break
        }
        return path
    }

    func drawing(size: NSSize) -> PlotDrawing {
        var result = PlotDrawing()
        let bounds = NSRect(origin: .zero, size: size)
        result.rect(bounds, color: model.color("background"))
        let axes = model.activeAxes
        let curves = model.visibleCurves
        let legendSide = model.legendEnabled && model.legendPosition < 2 && !curves.isEmpty ? min(180.0, max(100, size.width * 0.23)) : 0
        let legendRows = model.legendEnabled && model.legendPosition >= 2 ? min(5, max(1, Int(ceil(Double(curves.count) / max(1, floor((size.width - 80) / 180)))))) : 0
        let legendHeight = Double(legendRows) * 21 + (legendRows > 0 ? 8 : 0)
        var left = axes.contains(.left) ? 78.0 : 22.0
        var right = axes.contains(.right) ? 78.0 : 22.0
        var bottom = axes.contains(.bottom) ? 66.0 : 22.0
        var top = axes.contains(.top) ? 66.0 : 22.0
        if model.legendPosition == 0 { left += legendSide }
        if model.legendPosition == 1 { right += legendSide }
        if model.legendPosition == 2 { bottom += legendHeight }
        if model.legendPosition == 3 { top += legendHeight }
        if model.titleEnabled && !model.title.isEmpty { top += 32 }
        let area = NSRect(x: left, y: bottom, width: max(10, size.width - left - right), height: max(10, size.height - bottom - top))
        plotArea = area
        result.rect(area, color: model.color("canvas"))
        let scales = Dictionary(uniqueKeysWithValues: axes.compactMap { id in model.scale(id).map { (id, $0) } })
        warnings = []
        for curve in curves {
            if curve.hasOutOfRangeValues { warnings.append(L("\(curve.name): Werte außerhalb des darstellbaren Bereichs", "\(curve.name): values exceed the display range")) }
            else if curve.points.isEmpty { warnings.append(L("\(curve.name): keine darstellbaren Punkte", "\(curve.name): no displayable points")) }
            else if (model.axes[curve.xAxis]!.logarithmic && curve.points.contains { $0.x <= 0 }) || (model.axes[curve.yAxis]!.logarithmic && curve.points.contains { $0.y <= 0 }) {
                warnings.append(L("\(curve.name): nichtpositive Werte auf logarithmischer Achse ausgelassen", "\(curve.name): nonpositive values omitted on logarithmic axis"))
            }
        }
        for id in axes where scales[id] == nil { warnings.append(L("\(id.title): Bereich nicht darstellbar", "\(id.title): range cannot be displayed")) }
        if model.marker.visible {
            if (model.axes[.bottom]!.logarithmic && model.marker.x <= 0) || (model.axes[.left]!.logarithmic && model.marker.y <= 0) {
                warnings.append(L("Marker: Die Position auf einer logarithmischen Achse muss größer als 0 sein.","Marker: the position on a logarithmic axis must be greater than 0."))
            } else if !axes.contains(.bottom) || !axes.contains(.left) {
                warnings.append(L("Der Marker benötigt die Achsen X unten und Y links.","The marker requires the bottom X and left Y axes."))
            }
        }
        func position(_ value: Double, _ id: PlotAxisID) -> CGFloat? {
            guard let fraction = scales[id]?.fraction(value), abs(fraction) < 1e6 else { return nil }
            return id.horizontal ? area.minX + fraction * area.width : area.minY + fraction * area.height
        }
        if model.gridEnabled {
            for horizontal in [true, false] {
                let id: PlotAxisID = horizontal ? (axes.contains(.bottom) ? .bottom : .top) : (axes.contains(.left) ? .left : .right)
                guard let scale = scales[id] else { continue }
                for minor in [true, false] {
                    if minor ? (horizontal ? !model.minorX : !model.minorY) : (horizontal ? !model.majorX : !model.majorY) { continue }
                    for tick in minor ? scale.minorTicks : scale.ticks {
                        guard let p = position(tick, id) else { continue }
                        result.line(horizontal ? NSPoint(x: p, y: area.minY) : NSPoint(x: area.minX, y: p), horizontal ? NSPoint(x: p, y: area.maxY) : NSPoint(x: area.maxX, y: p), color: model.color(minor ? "minorGrid" : "grid"), width: minor ? 0.5 : 0.7)
                    }
                }
            }
        }
        for curve in curves {
            let path = NSBezierPath(); var connected = false
            for p in curve.points {
                guard let x = position(p.x, curve.xAxis), let y = position(p.y, curve.yAxis) else { connected = false; continue }
                let point = NSPoint(x: x, y: y)
                if connected { path.line(to: point) } else { path.move(to: point); connected = true }
                if curve.symbol > 0 || curve.lineStyle == 3, area.contains(point) {
                    let symbol = curve.symbol > 0 ? curve.symbol : 1
                    result.strokes.append(.init(path: Self.symbol(symbol, at: point, size: curve.symbolSize), color: curve.color, fill: symbol < 9 || symbol >= 14, width: 1, clip: area))
                }
            }
            if curve.lineStyle != 3 {
                result.strokes.append(.init(path: path, color: curve.color, width: model.lineWidth, dash: curve.lineStyle == 1 ? [7,4] : curve.lineStyle == 2 ? [2,3] : [], clip: area))
            }
        }
        for id in PlotAxisID.allCases where axes.contains(id) {
            guard let scale = scales[id] else { continue }
            let baseline = id == .bottom ? area.minY : id == .top ? area.maxY : id == .left ? area.minX : area.maxX
            let outward: CGFloat = id == .bottom || id == .left ? -1 : 1
            result.line(id.horizontal ? NSPoint(x: area.minX, y: baseline) : NSPoint(x: baseline, y: area.minY), id.horizontal ? NSPoint(x: area.maxX, y: baseline) : NSPoint(x: baseline, y: area.maxY), color: model.color("ticks"))
            // All explicit ticks remain visible; labels are thinned to avoid overlap.
            let capacity = max(2, Int((id.horizontal ? area.width / 74 : area.height / 28)))
            let stride = max(1, Int(ceil(Double(scale.ticks.count) / Double(capacity))))
            for (index, tick) in scale.ticks.enumerated() {
                guard let p = position(tick, id) else { continue }
                result.line(id.horizontal ? NSPoint(x:p,y:baseline) : NSPoint(x:baseline,y:p), id.horizontal ? NSPoint(x:p,y:baseline+outward*5) : NSPoint(x:baseline+outward*5,y:p), color:model.color("ticks"))
                if index % stride != 0 { continue }
                let rect = id.horizontal ? NSRect(x:p-42,y:baseline+(id == .bottom ? -24 : 8),width:84,height:16) : NSRect(x:baseline+(id == .left ? -67 : 9),y:p-8,width:58,height:16)
                result.texts.append(.init(value:model.format(tick),rect:rect,size:10,color:model.color("font"),alignment:id.horizontal ? .center : id == .left ? .right : .left))
            }
            let title = model.axisTitle(id)
            if !title.isEmpty {
                let rect = id.horizontal ? NSRect(x:area.minX,y:baseline+(id == .bottom ? -48 : 31),width:area.width,height:18) : NSRect(x:baseline+(id == .left ? -62 : 62)-area.height/2,y:area.midY-9,width:area.height,height:18)
                result.texts.append(.init(value:title,rect:rect,size:12,color:model.color("font"),rotation:id.horizontal ? 0 : 90))
            }
        }
        if model.marker.visible, let x = position(model.marker.x, .bottom), let y = position(model.marker.y, .left) {
            if model.marker.line == 1 || model.marker.line == 3, y >= area.minY, y <= area.maxY { result.line(NSPoint(x:area.minX,y:y),NSPoint(x:area.maxX,y:y),color:model.color("markerLine"),dash:[4,3]) }
            if model.marker.line == 2 || model.marker.line == 3, x >= area.minX, x <= area.maxX { result.line(NSPoint(x:x,y:area.minY),NSPoint(x:x,y:area.maxY),color:model.color("markerLine"),dash:[4,3]) }
            if area.contains(NSPoint(x:x,y:y)) { result.strokes.append(.init(path:Self.symbol(model.marker.symbol,at:NSPoint(x:x,y:y),size:model.marker.size),color:model.color("markerSymbol"),fill:model.marker.symbol < 9 || model.marker.symbol >= 14,width:1,clip:area)) }
        }
        if model.titleEnabled { result.texts.append(.init(value:model.title,rect:NSRect(x:20,y:size.height-30,width:size.width-40,height:24),size:17,color:model.color("font"),bold:true)) }
        if model.legendEnabled {
            let columns = max(1, Int(floor((size.width - 80) / 180)))
            let capacity = model.legendPosition < 2 ? max(1,Int(area.height/22)) : columns * 5
            for (index,curve) in curves.prefix(capacity).enumerated() {
                let x: CGFloat, y: CGFloat, width: CGFloat
                if model.legendPosition < 2 {
                    x = model.legendPosition == 0 ? 10 : size.width-legendSide+8; y = area.maxY-Double(index+1)*22; width = legendSide-20
                } else {
                    width = (size.width-80)/CGFloat(columns)
                    x = 40+CGFloat(index%columns)*width
                    y = model.legendPosition == 2 ? 10+CGFloat(legendRows-1-index/columns)*21 : size.height-(model.titleEnabled ? 58:26)-CGFloat(index/columns)*21
                }
                result.line(NSPoint(x:x,y:y+8),NSPoint(x:x+22,y:y+8),color:curve.color,width:model.lineWidth)
                result.texts.append(.init(value:curve.name,rect:NSRect(x:x+29,y:y,width:width-32,height:18),color:model.color("font"),alignment:.left))
            }
            if curves.count > capacity { warnings.append(L("Weitere Kurvennamen passen nicht in die Legende.","Additional curve names do not fit in the legend.")) }
        }
        if curves.isEmpty || curves.allSatisfy({ $0.points.isEmpty }) {
            result.texts.append(.init(value:curves.contains(where: \.hasOutOfRangeValues) ? L("Werte außerhalb des darstellbaren Bereichs","Values exceed the display range") : L("Keine darstellbaren Punkte","No displayable points"),rect:area.insetBy(dx:8,dy:max(0,area.height/2-20)),size:13,color:model.color("font")))
        }
        return result
    }

    override func draw(_ dirtyRect: NSRect) {
        drawing(size: bounds.size).draw()
        if let start = dragStart, let end = dragEnd {
            NSGraphicsContext.saveGraphicsState(); plotArea.clip()
            let rect = NSRect(x:min(start.x,end.x),y:min(start.y,end.y),width:abs(end.x-start.x),height:abs(end.y-start.y))
            NSColor.controlAccentColor.withAlphaComponent(0.15).setFill(); rect.fill()
            NSColor.controlAccentColor.setStroke(); NSBezierPath(rect:rect).stroke(); NSGraphicsContext.restoreGraphicsState()
        }
        if let hover, plotArea.contains(hover) {
            let xID: PlotAxisID = model.activeAxes.contains(.bottom) ? .bottom : .top
            let yID: PlotAxisID = model.activeAxes.contains(.left) ? .left : .right
            if let x = model.scale(xID), let y = model.scale(yID) {
                let text = "x = \(model.format(x.value(at:(hover.x-plotArea.minX)/plotArea.width)))   y = \(model.format(y.value(at:(hover.y-plotArea.minY)/plotArea.height)))"
                statusChanged?(text)
            }
        } else { statusChanged?(warnings.joined(separator:" · ")) }
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        tracking = NSTrackingArea(rect:.zero,options:[.mouseMoved,.mouseEnteredAndExited,.activeInKeyWindow,.inVisibleRect],owner:self,userInfo:nil)
        addTrackingArea(tracking!)
    }
    override func mouseMoved(with event: NSEvent) { hover = convert(event.locationInWindow,from:nil); needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hover = nil; needsDisplay = true }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        if event.clickCount == 2 { model.resetZoom(); return }
        let p = convert(event.locationInWindow,from:nil)
        if plotArea.contains(p) { dragStart=p; dragEnd=p }
    }
    override func mouseDragged(with event: NSEvent) {
        guard dragStart != nil else { return }
        let p=convert(event.locationInWindow,from:nil)
        dragEnd=NSPoint(x:min(plotArea.maxX,max(plotArea.minX,p.x)),y:min(plotArea.maxY,max(plotArea.minY,p.y))); needsDisplay=true
    }
    override func mouseUp(with event: NSEvent) {
        if let a=dragStart,let b=dragEnd { model.zoom(to:NSRect(x:min(a.x,b.x),y:min(a.y,b.y),width:abs(a.x-b.x),height:abs(a.y-b.y)),in:plotArea) }
        dragStart=nil; dragEnd=nil; needsDisplay=true
    }
    override func rightMouseDown(with event: NSEvent) { model.zoomBack() }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 || event.charactersIgnoringModifiers == "0" { model.resetZoom() }
        else if event.charactersIgnoringModifiers == "-" { model.zoomBack() }
        else { super.keyDown(with:event) }
    }
}
