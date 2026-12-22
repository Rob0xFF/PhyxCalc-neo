import SwiftUI
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

enum NeoPlotAxisID: Int, CaseIterable, Identifiable {
    case bottom, top, left, right
    var id: Int { rawValue }
    var horizontal: Bool { self == .bottom || self == .top }
    func title(_ language: String) -> String {
        let values = language == "en" ? ["X bottom", "X top", "Y left", "Y right"] : ["X unten", "X oben", "Y links", "Y rechts"]
        return values[rawValue]
    }
}
struct NeoPlotAxisOptions {
    var logarithmic = false
    var inverted = false
    var manual = false
    var minimum = "0"
    var maximum = "10"
    var title = ""
}
struct NeoPlotMarker {
    var visible = false
    var x = "0"
    var y = "0"
    var title = ""
    var lines = 3
    var xAxis = NeoPlotAxisID.bottom
    var yAxis = NeoPlotAxisID.left
}
/// Double coordinates are only a drawing projection. No plotted or edited
/// coordinate is returned to the original-precision calculator.
struct NeoPlotSeries: Identifiable {
    struct Source: Equatable {
        let name: String
        let points: [CGPoint]
        let units: [String]
        let logarithmic: Bool
        let hasOutOfRangeValues: Bool
    }
    let id: UUID
    var name: String
    var points: [CGPoint]
    var units: [String]
    var logarithmic: Bool
    var visible = true
    var color: Color
    var lineStyle = 0
    var xAxis = NeoPlotAxisID.bottom
    var yAxis = NeoPlotAxisID.left
    var hasOutOfRangeValues = false
    init(id: UUID = UUID(), name: String, points: [CGPoint], units: [String] = [], logarithmic: Bool = false, color: Color = .blue) {
        self.id = id; self.name = name; self.points = points; self.units = units; self.logarithmic = logarithmic; self.color = color
    }
    var source: Source { Source(name: name, points: points, units: units, logarithmic: logarithmic, hasOutOfRangeValues: hasOutOfRangeValues) }

    /// Core datasets append in order; SwiftUI callers may rebuild their UUIDs
    /// on every update. Match the unchanged source at its index, never merely
    /// its name (two distinct datasets may have the same expression).
    static func merging(_ incoming: [NeoPlotSeries], previousSource: [Source], displayed: [NeoPlotSeries]) -> [NeoPlotSeries] {
        incoming.enumerated().map { index, next in
            guard index < previousSource.count, index < displayed.count, previousSource[index] == next.source else { return next }
            var preserved = displayed[index]
            preserved.name = next.name; preserved.points = next.points; preserved.units = next.units
            preserved.logarithmic = next.logarithmic; preserved.hasOutOfRangeValues = next.hasOutOfRangeValues
            return preserved
        }
    }
    static func from(_ dataset: [String: Any], index: Int = 0) -> NeoPlotSeries {
        let colors: [Color] = [.blue, .orange, .green, .pink, .purple, .teal, .red]
        var result = NeoPlotSeries(name: dataset["name"] as? String ?? "\(index + 1)", points: [],
            units: dataset["units"] as? [String] ?? [], logarithmic: dataset["logarithmic"] as? Bool ?? false, color: colors[index % colors.count])
        func value(_ raw: Any?) -> Double? {
            let string = String(describing: raw ?? "")
            guard let number = Double(string), number.isFinite else { return nil }
            let mantissa = string.lowercased().split(separator: "e").first ?? ""
            if number == 0 && mantissa.contains(where: { "123456789".contains($0) }) { return nil }
            return number
        }
        let rows: [[String: Any]] = (dataset["points"] as? [[String: Any]]) ??
            (dataset["data"] as? [[String]] ?? []).filter { $0.count >= 2 }.map { ["x": $0[0], "y": $0[1]] }
        for row in rows {
            if let x = value(row["x"]), let y = value(row["y"]) { result.points.append(CGPoint(x: x, y: y)) }
            else { result.hasOutOfRangeValues = true }
        }
        if result.hasOutOfRangeValues { result.points = [] }
        return result
    }
}

struct NeoPlotScale {
    let lower: Double, upper: Double
    let logarithmic: Bool, inverted: Bool
    var low: Double { logarithmic ? log10(lower) : lower }
    var high: Double { logarithmic ? log10(upper) : upper }
    func fraction(_ value: Double) -> Double? {
        guard value.isFinite, !logarithmic || value > 0 else { return nil }
        let transformed = logarithmic ? log10(value) : value
        let result = (transformed - low) / (high - low)
        return result.isFinite ? (inverted ? 1 - result : result) : nil
    }
    func value(at fraction: Double) -> Double {
        let value = low + (inverted ? 1 - fraction : fraction) * (high - low)
        return logarithmic ? pow(10, value) : value
    }
    var ticks: [Double] {
        let rough = (high - low) / 5
        guard rough.isFinite, rough > 0 else { return [] }
        let magnitude = pow(10, floor(log10(rough)))
        let step = ([1.0, 2, 2.5, 5, 10].first { $0 * magnitude >= rough } ?? 10) * magnitude
        guard step.isFinite, step > 0 else { return [] }
        let start = ceil(low / step) * step
        guard start.isFinite else { return [] }
        return (0..<min(12, max(0, Int(min(12, (high - start) / step + 1))))).map {
            let value = start + Double($0) * step
            return logarithmic ? pow(10, value) : abs(value) < step * 1e-9 ? 0 : value
        }.filter(\.isFinite)
    }
    static func make(_ values: [Double], logarithmic: Bool, inverted: Bool, limits: ClosedRange<Double>? = nil) -> NeoPlotScale? {
        let valid = values.filter { $0.isFinite && (!logarithmic || $0 > 0) }
        guard !valid.isEmpty || limits != nil else { return nil }
        var low = limits?.lowerBound ?? valid.min()!, high = limits?.upperBound ?? valid.max()!
        if low == high && limits == nil {
            if logarithmic { low /= 10; high *= 10 }
            else { let pad = max(0.5, abs(low) * 0.05); low -= pad; high += pad }
        }
        guard low.isFinite, high.isFinite, low < high, (high - low).isFinite, !logarithmic || low > 0 else { return nil }
        let scale = NeoPlotScale(lower: low, upper: high, logarithmic: logarithmic, inverted: inverted)
        guard (scale.high - scale.low).isFinite, scale.high > scale.low else { return nil }
        return scale
    }
}

@MainActor
struct NeoPlotView: View {
    private let sourceSeries: [NeoPlotSeries]
    @NeoViewState private var curves: [NeoPlotSeries]
    @NeoViewState private var sourceSnapshot: [NeoPlotSeries.Source]
    let language: String
    let decimalSeparator: String
    @NeoViewState private var axes: [NeoPlotAxisID: NeoPlotAxisOptions]
    @NeoViewState private var grid = true
    @NeoViewState private var lineWidth = 2.0
    @NeoViewState private var title = ""
    @NeoViewState private var viewport: [NeoPlotAxisID: ClosedRange<Double>] = [:]
    @NeoViewState private var marker = NeoPlotMarker()
    @NeoViewState private var legendPosition = 2
    @NeoViewState private var showingOptions = false
    @NeoViewState private var exporting = false
    @NeoViewState private var exportDocument = NeoPlotExportDocument(data: Data())
    @NeoViewState private var exportType = UTType.png
    @NeoViewState private var exportName = "PhyxCalc neo.png"
    @NeoViewState private var shareItem: NeoPlotShareItem?
    @NeoViewState private var error: String?
    @Environment(\.dismiss) private var dismiss

    init(series: [NeoPlotSeries], language: String = "de", decimalSeparator: String = ",") {
        sourceSeries = series; _curves = State(initialValue: series)
        _sourceSnapshot = State(initialValue: series.map(\.source))
        self.language = language; self.decimalSeparator = decimalSeparator
        var options = Dictionary(uniqueKeysWithValues: NeoPlotAxisID.allCases.map { ($0, NeoPlotAxisOptions()) })
        options[.bottom]?.logarithmic = series.contains(where: \.logarithmic)
        _axes = State(initialValue: options)
    }
    init(datasets: [[String: Any]], language: String = "de", decimalSeparator: String = ",") {
        self.init(series: datasets.enumerated().map { NeoPlotSeries.from($0.element, index: $0.offset) }, language: language, decimalSeparator: decimalSeparator)
    }
    private func l(_ de: String, _ en: String) -> String { language == "en" ? en : de }
    private var visible: [NeoPlotSeries] { curves.filter(\.visible) }
    private func limits(_ low: String, _ high: String) -> ClosedRange<Double>? {
        guard let a = Double(low.replacingOccurrences(of: ",", with: ".")), let b = Double(high.replacingOccurrences(of: ",", with: ".")), a.isFinite, b.isFinite, a < b else { return nil }
        return a...b
    }
    private var scales: [NeoPlotAxisID: NeoPlotScale]? {
        guard !visible.isEmpty else { return nil }
        var result: [NeoPlotAxisID: NeoPlotScale] = [:]
        for axis in Set(visible.flatMap { [$0.xAxis, $0.yAxis] }) {
            let option = axes[axis] ?? NeoPlotAxisOptions()
            if option.manual && limits(option.minimum, option.maximum) == nil { return nil }
            let values = visible.filter { axis.horizontal ? $0.xAxis == axis : $0.yAxis == axis }.flatMap(\.points)
                .map { Double(axis.horizontal ? $0.x : $0.y) }
            guard let scale = NeoPlotScale.make(values, logarithmic: option.logarithmic, inverted: option.inverted,
                limits: viewport[axis] ?? (option.manual ? limits(option.minimum, option.maximum) : nil)) else { return nil }
            result[axis] = scale
        }
        return result
    }
    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                if !title.isEmpty { Text(title).font(.headline).padding(.top, 8) }
                if legendPosition == 3 { legend }
                if let scales {
                    HStack(spacing: 0) {
                        if legendPosition == 0 { legend.frame(maxWidth: 120) }
                        GeometryReader { geometry in
                            NeoPlotCanvas(curves: visible, scales: scales, axes: axes, marker: marker, grid: grid, lineWidth: lineWidth, decimalSeparator: decimalSeparator)
                                .contentShape(Rectangle())
                                .gesture(MagnificationGesture().onEnded { zoom(Double($0)) })
                                .simultaneousGesture(DragGesture(minimumDistance: 8).onEnded { pan($0.translation, size: geometry.size) })
                                .onTapGesture(count: 2) { viewport = [:] }
                                .accessibilityLabel(l("Diagramm mit \(visible.count) Kurven", "Plot with \(visible.count) curves"))
                        }
                        if legendPosition == 1 { legend.frame(maxWidth: 120) }
                    }
                } else {
                    ContentUnavailableView(l("Keine darstellbaren Werte", "No plottable values"), systemImage: "chart.xyaxis.line",
                        description: Text(l("Prüfe Kurvenauswahl, Achsengrenzen und logarithmische Skalierung.", "Check selected curves, axis limits and logarithmic scales.")))
                }
                if visible.contains(where: \.hasOutOfRangeValues) {
                    Text(l("Ein Datensatz überschreitet den darstellbaren Zahlenbereich.", "A dataset exceeds the plottable numeric range."))
                        .font(.caption).foregroundStyle(.secondary).padding(.horizontal)
                }
                if legendPosition == 2 { legend }
            }
            .navigationTitle(l("Diagramm", "Plot"))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(l("Fertig", "Done")) { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(l("Vergrößern", "Zoom in"), systemImage: "plus.magnifyingglass") { zoom(1.5) }.disabled(scales == nil)
                        Button(l("Verkleinern", "Zoom out"), systemImage: "minus.magnifyingglass") { zoom(1 / 1.5) }.disabled(scales == nil)
                        Button(l("Ansicht zurücksetzen", "Reset view"), systemImage: "arrow.counterclockwise") { viewport = [:] }
                        Button(l("Einstellungen", "Settings"), systemImage: "slider.horizontal.3") { showingOptions = true }
                        Divider()
                        Menu(l("Teilen", "Share")) { exportButtons(share: true) }.disabled(scales == nil)
                        Menu(l("Sichern", "Save")) { exportButtons(share: false) }.disabled(scales == nil)
                    } label: { Image(systemName: "ellipsis.circle") }
                    .accessibilityLabel(l("Diagrammaktionen", "Plot actions"))
                }
            }
            .sheet(isPresented: $showingOptions) { options }
            .onChange(of: sourceSeries.map(\.source)) { _, next in
                curves = NeoPlotSeries.merging(sourceSeries, previousSource: sourceSnapshot, displayed: curves)
                sourceSnapshot = next
            }
            .sheet(item: $shareItem) { NeoPlotShareSheet(url: $0.url) }
            .fileExporter(isPresented: $exporting, document: exportDocument, contentType: exportType, defaultFilename: exportName) {
                if case .failure(let failure) = $0 { error = failure.localizedDescription }
            }
            .alert(l("Export nicht möglich", "Unable to export"), isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK") { error = nil }
            } message: { Text(error ?? "") }
        }
    }
    private var legend: some View {
        ScrollView(legendPosition < 2 ? .vertical : .horizontal) {
            let layout = legendPosition < 2 ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 14))
            layout {
                ForEach($curves) { $curve in
                    Button { curve.visible.toggle() } label: {
                        Label(curve.name, systemImage: curve.visible ? "circle.fill" : "circle")
                            .foregroundStyle(curve.visible ? curve.color : .secondary)
                    }.buttonStyle(.plain)
                }
            }.font(.caption).padding(8)
        }
    }
    private func axisBinding<Value>(_ axis: NeoPlotAxisID, _ path: WritableKeyPath<NeoPlotAxisOptions, Value>) -> Binding<Value> {
        Binding(get: { (axes[axis] ?? NeoPlotAxisOptions())[keyPath: path] }, set: { axes[axis, default: NeoPlotAxisOptions()][keyPath: path] = $0 })
    }
    private var options: some View {
        NavigationStack {
            Form {
                Section(l("Darstellung", "Appearance")) {
                    TextField(l("Titel", "Title"), text: $title)
                    Toggle(l("Raster", "Grid"), isOn: $grid)
                    Slider(value: $lineWidth, in: 0.5...6) { Text(l("Linienbreite", "Line width")) }
                    Picker(l("Legende", "Legend"), selection: $legendPosition) {
                        Text(l("Links", "Left")).tag(0); Text(l("Rechts", "Right")).tag(1)
                        Text(l("Unten", "Bottom")).tag(2); Text(l("Oben", "Top")).tag(3)
                    }
                }
                ForEach(NeoPlotAxisID.allCases) { axis in
                    Section(axis.title(language)) {
                        TextField(l("Titel", "Title"), text: axisBinding(axis, \.title))
                        Toggle(l("Logarithmisch", "Logarithmic"), isOn: axisBinding(axis, \.logarithmic))
                        Toggle(l("Umkehren", "Invert"), isOn: axisBinding(axis, \.inverted))
                        Toggle(l("Grenzen festlegen", "Set limits"), isOn: axisBinding(axis, \.manual))
                        if axes[axis]?.manual == true {
                            TextField(l("Minimum", "Minimum"), text: axisBinding(axis, \.minimum))
                            TextField(l("Maximum", "Maximum"), text: axisBinding(axis, \.maximum))
                        }
                    }
                }
                Section(l("Kurven", "Curves")) {
                    ForEach($curves) { $curve in
                        VStack(alignment: .leading) {
                            Toggle(curve.name, isOn: $curve.visible)
                            ColorPicker(l("Farbe", "Color"), selection: $curve.color, supportsOpacity: false)
                            Picker(l("X-Achse", "X axis"), selection: $curve.xAxis) {
                                Text(NeoPlotAxisID.bottom.title(language)).tag(NeoPlotAxisID.bottom); Text(NeoPlotAxisID.top.title(language)).tag(NeoPlotAxisID.top)
                            }
                            Picker(l("Y-Achse", "Y axis"), selection: $curve.yAxis) {
                                Text(NeoPlotAxisID.left.title(language)).tag(NeoPlotAxisID.left); Text(NeoPlotAxisID.right.title(language)).tag(NeoPlotAxisID.right)
                            }
                            Picker(l("Linie", "Line"), selection: $curve.lineStyle) {
                                Text(l("Durchgezogen", "Solid")).tag(0); Text(l("Gestrichelt", "Dashed")).tag(1)
                                Text(l("Gepunktet", "Dotted")).tag(2); Text(l("Punkte", "Points")).tag(3)
                            }
                        }
                    }
                }
                Section(l("Markierung", "Marker")) {
                    Toggle(l("Anzeigen", "Show"), isOn: $marker.visible)
                    if marker.visible {
                        TextField("X", text: $marker.x); TextField("Y", text: $marker.y)
                        TextField(l("Beschriftung", "Label"), text: $marker.title)
                        Picker(l("Linien", "Lines"), selection: $marker.lines) {
                            Text(l("Keine", "None")).tag(0); Text(l("Senkrecht", "Vertical")).tag(1)
                            Text(l("Waagerecht", "Horizontal")).tag(2); Text(l("Beide", "Both")).tag(3)
                        }
                        Picker(l("X-Achse", "X axis"), selection: $marker.xAxis) {
                            Text(NeoPlotAxisID.bottom.title(language)).tag(NeoPlotAxisID.bottom); Text(NeoPlotAxisID.top.title(language)).tag(NeoPlotAxisID.top)
                        }
                        Picker(l("Y-Achse", "Y axis"), selection: $marker.yAxis) {
                            Text(NeoPlotAxisID.left.title(language)).tag(NeoPlotAxisID.left); Text(NeoPlotAxisID.right.title(language)).tag(NeoPlotAxisID.right)
                        }
                    }
                }
            }
            .navigationTitle(l("Diagrammeinstellungen", "Plot settings"))
            .toolbarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(l("Fertig", "Done")) { viewport = [:]; showingOptions = false } } }
        }
    }
    private func zoom(_ factor: Double) {
        guard let scales, factor.isFinite, factor > 0 else { return }
        func range(_ scale: NeoPlotScale) -> ClosedRange<Double>? {
            let a = scale.value(at: 0.5 - 0.5 / factor), b = scale.value(at: 0.5 + 0.5 / factor)
            return a.isFinite && b.isFinite && a != b ? min(a, b)...max(a, b) : nil
        }
        var next: [NeoPlotAxisID: ClosedRange<Double>] = [:]
        for (axis, scale) in scales { guard let limits = range(scale) else { return }; next[axis] = limits }
        viewport = next
    }
    private func pan(_ translation: CGSize, size: CGSize) {
        guard let scales else { return }
        let dx = Double(translation.width / max(1, size.width - 80)), dy = Double(translation.height / max(1, size.height - 60))
        var next: [NeoPlotAxisID: ClosedRange<Double>] = [:]
        for (axis, scale) in scales {
            let delta = axis.horizontal ? -dx : dy
            let a = scale.value(at: delta), b = scale.value(at: 1 + delta)
            guard a.isFinite, b.isFinite, a != b else { return }
            next[axis] = min(a, b)...max(a, b)
        }
        viewport = next
    }
    @ViewBuilder private func exportButtons(share: Bool) -> some View {
        ForEach(["PDF", "PNG", "SVG"], id: \.self) { format in Button(format) { export(format, share: share) } }
    }
    private func export(_ format: String, share: Bool) {
        guard let scales else { return }
        do {
            let canvas = NeoPlotCanvas(curves: visible, scales: scales, axes: axes, marker: marker, grid: grid, lineWidth: lineWidth, decimalSeparator: decimalSeparator, title: title, exportLegend: true, legendPosition: legendPosition)
            let data = try NeoPlotExport.render(canvas, format: format)
            exportType = format == "PDF" ? .pdf : format == "PNG" ? .png : .svg
            exportName = "PhyxCalc neo." + format.lowercased()
            if share {
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent("PhyxCalcNeo-" + UUID().uuidString)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let url = directory.appendingPathComponent(exportName); try data.write(to: url)
                shareItem = NeoPlotShareItem(url: url)
            } else { exportDocument = NeoPlotExportDocument(data: data); exporting = true }
        } catch { self.error = error is NeoPlotExportError ? l("Die Exportdatei konnte nicht erstellt werden.", "The export file could not be created.") : error.localizedDescription }
    }
}

/// This test entry point exercises the same renderer as the Share/Save actions.
@MainActor
enum NeoPlotExport {
    static func writeSamples(to directory: URL) throws -> [URL] {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let first = NeoPlotSeries(name: "sin(x) & α", points: (0...100).map { CGPoint(x: Double($0) / 10, y: sin(Double($0) / 10)) }, units: ["s", "m"])
        var second = NeoPlotSeries(name: "exp(x)", points: (0...100).map { CGPoint(x: Double($0) / 10 + 1, y: exp(Double($0) / 20)) }, color: .orange)
        second.xAxis = .top; second.yAxis = .right; second.lineStyle = 1
        let curves = [first, second]
        var axes = Dictionary(uniqueKeysWithValues: NeoPlotAxisID.allCases.map { ($0, NeoPlotAxisOptions()) })
        axes[.right]?.logarithmic = true; axes[.top]?.title = "Zeit & Winkel <α>"
        var scales: [NeoPlotAxisID: NeoPlotScale] = [:]
        for axis in NeoPlotAxisID.allCases {
            let values = curves.filter { axis.horizontal ? $0.xAxis == axis : $0.yAxis == axis }.flatMap(\.points).map { Double(axis.horizontal ? $0.x : $0.y) }
            scales[axis] = NeoPlotScale.make(values, logarithmic: axis == .right, inverted: false)
        }
        let marker = NeoPlotMarker(visible: true, x: "3,141592653589793", y: "0", title: "π", lines: 3)
        let canvas = NeoPlotCanvas(curves: curves, scales: scales, axes: axes, marker: marker, grid: true, lineWidth: 2, decimalSeparator: ",", title: "PhyxCalc neo · α", exportLegend: true)
        return try ["PDF", "PNG", "SVG"].map { format in
            let url = directory.appendingPathComponent("neo-plot." + format.lowercased())
            try render(canvas, format: format).write(to: url)
            return url
        }
    }
    fileprivate static func render(_ canvas: NeoPlotCanvas, format: String, size: CGSize = CGSize(width: 1200, height: 800)) throws -> Data {
        if format == "SVG" { return Data(canvas.svg(size: size).utf8) }
        let renderer = ImageRenderer(content: canvas.frame(width: size.width, height: size.height).background(.white).environment(\.colorScheme, .light))
        renderer.scale = 1
        if format == "PNG" {
            #if os(iOS)
            guard let bytes = renderer.uiImage?.pngData() else { throw NeoPlotExportError.failed }
            #else
            guard let tiff = renderer.nsImage?.tiffRepresentation, let image = NSBitmapImageRep(data: tiff), let bytes = image.representation(using: .png, properties: [:]) else { throw NeoPlotExportError.failed }
            #endif
            return bytes
        }
        let buffer = NSMutableData()
        guard let consumer = CGDataConsumer(data: buffer as CFMutableData) else { throw NeoPlotExportError.failed }
        var rect = CGRect(origin: .zero, size: size)
        guard let context = CGContext(consumer: consumer, mediaBox: &rect, nil) else { throw NeoPlotExportError.failed }
        context.beginPDFPage(nil)
        renderer.render { _, draw in draw(context) }
        context.endPDFPage(); context.closePDF()
        return buffer as Data
    }
}

private struct NeoPlotCanvas: View {
    let curves: [NeoPlotSeries]
    let scales: [NeoPlotAxisID: NeoPlotScale]
    let axes: [NeoPlotAxisID: NeoPlotAxisOptions]
    let marker: NeoPlotMarker
    let grid: Bool, lineWidth: Double, decimalSeparator: String
    var title = ""
    var exportLegend = false
    var legendPosition = 2
    private var legendHeight: CGFloat { exportLegend && legendPosition >= 2 ? CGFloat((curves.count + 2) / 3) * 20 + 8 : 0 }
    private func area(_ size: CGSize) -> CGRect {
        let left: CGFloat = (scales[.left] == nil ? 22 : 68) + (exportLegend && legendPosition == 0 ? 230 : 0)
        let right: CGFloat = (scales[.right] == nil ? 22 : 68) + (exportLegend && legendPosition == 1 ? 230 : 0)
        let top: CGFloat = (scales[.top] == nil ? 18 : 44) + (title.isEmpty ? 0 : 26) + (legendPosition == 3 ? legendHeight : 0)
        let bottom: CGFloat = (scales[.bottom] == nil ? 20 : 48) + (legendPosition == 2 ? legendHeight : 0)
        return CGRect(x: left, y: top, width: max(1, size.width - left - right), height: max(1, size.height - top - bottom))
    }
    private func number(_ value: Double) -> String { String(format: "%.5g", value).replacingOccurrences(of: ".", with: decimalSeparator) }
    private func point(_ value: CGPoint, xAxis: NeoPlotAxisID, yAxis: NeoPlotAxisID, area: CGRect) -> CGPoint? {
        guard let x = scales[xAxis], let y = scales[yAxis], let a = x.fraction(Double(value.x)), let b = y.fraction(Double(value.y)) else { return nil }
        let point = CGPoint(x: area.minX + a * area.width, y: area.maxY - b * area.height)
        return point.x.isFinite && point.y.isFinite ? point : nil
    }
    private func titlePoint(_ axis: NeoPlotAxisID, area a: CGRect) -> CGPoint {
        switch axis {
        case .bottom: return CGPoint(x: a.midX, y: a.maxY + 36)
        case .top: return CGPoint(x: a.midX, y: a.minY - 32)
        case .left: return CGPoint(x: a.minX - 55, y: a.midY)
        case .right: return CGPoint(x: a.maxX + 55, y: a.midY)
        }
    }
    private func tickPoint(_ axis: NeoPlotAxisID, fraction: Double, area a: CGRect) -> CGPoint {
        switch axis {
        case .bottom: return CGPoint(x: a.minX + fraction * a.width, y: a.maxY + 15)
        case .top: return CGPoint(x: a.minX + fraction * a.width, y: a.minY - 14)
        case .left: return CGPoint(x: a.minX - 7, y: a.maxY - fraction * a.height)
        case .right: return CGPoint(x: a.maxX + 7, y: a.maxY - fraction * a.height)
        }
    }
    private func gridPath(_ axis: NeoPlotAxisID, fraction: Double, area a: CGRect) -> Path {
        var path = Path()
        let horizontalReference = scales[.bottom] == nil ? NeoPlotAxisID.top : .bottom
        let verticalReference = scales[.left] == nil ? NeoPlotAxisID.right : .left
        if axis == horizontalReference {
            let x = a.minX + fraction * a.width; path.move(to: CGPoint(x: x, y: a.minY)); path.addLine(to: CGPoint(x: x, y: a.maxY))
        } else if axis == verticalReference {
            let y = a.maxY - fraction * a.height; path.move(to: CGPoint(x: a.minX, y: y)); path.addLine(to: CGPoint(x: a.maxX, y: y))
        }
        return path
    }
    private func markerPoint(_ area: CGRect) -> CGPoint? {
        guard marker.visible, let x = Double(marker.x.replacingOccurrences(of: ",", with: ".")),
              let y = Double(marker.y.replacingOccurrences(of: ",", with: ".")) else { return nil }
        return point(CGPoint(x: x, y: y), xAxis: marker.xAxis, yAxis: marker.yAxis, area: area)
    }
    private func legendPoint(_ index: Int, size: CGSize) -> CGPoint {
        let a = area(size)
        if legendPosition == 0 { return CGPoint(x: 12, y: a.minY + CGFloat(index) * 20) }
        if legendPosition == 1 { return CGPoint(x: size.width - 220, y: a.minY + CGFloat(index) * 20) }
        let y: CGFloat = legendPosition == 2 ? size.height - legendHeight + 12 : (title.isEmpty ? 12 : 38)
        return CGPoint(x: a.minX + CGFloat(index % 3) * a.width / 3, y: y + CGFloat(index / 3) * 20)
    }
    var body: some View {
        Canvas { context, size in
            let a = area(size)
            for axis in NeoPlotAxisID.allCases {
                guard let scale = scales[axis] else { continue }
                for value in scale.ticks {
                    guard let f = scale.fraction(value) else { continue }
                    if grid { context.stroke(gridPath(axis, fraction: f, area: a), with: .color(.secondary.opacity(0.2)), lineWidth: 0.5) }
                    let anchor: UnitPoint = axis == .left ? .trailing : axis == .right ? .leading : .center
                    context.draw(Text(number(value)).font(.system(size: 10, design: .monospaced)).foregroundColor(.secondary), at: tickPoint(axis, fraction: f, area: a), anchor: anchor)
                }
                var titleContext = context
                let p = titlePoint(axis, area: a)
                titleContext.translateBy(x: p.x, y: p.y)
                if !axis.horizontal { titleContext.rotate(by: .degrees(axis == .left ? -90 : 90)) }
                titleContext.draw(Text(axisTitle(axis)).font(.caption).foregroundColor(.secondary), at: .zero)
            }
            context.stroke(Path(a), with: .color(.secondary.opacity(0.5)), lineWidth: 0.5)
            if !title.isEmpty { context.draw(Text(title).font(.headline), at: CGPoint(x: size.width / 2, y: 14)) }
            if exportLegend {
                for (index, curve) in curves.enumerated() {
                    let p = legendPoint(index, size: size)
                    context.fill(Path(ellipseIn: CGRect(x: p.x, y: p.y - 3, width: 6, height: 6)), with: .color(curve.color))
                    let name = curve.name.count > 35 ? String(curve.name.prefix(34)) + "…" : curve.name
                    context.draw(Text(name).font(.system(size: 11)).foregroundColor(curve.color), at: CGPoint(x: p.x + 12, y: p.y), anchor: .leading)
                }
            }
            var clipped = context; clipped.clip(to: Path(a))
            for curve in curves {
                var path = Path(); var connected = false
                for value in curve.points {
                    guard let p = point(value, xAxis: curve.xAxis, yAxis: curve.yAxis, area: a) else { connected = false; continue }
                    if curve.lineStyle == 3 { path.addEllipse(in: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4)) }
                    else if connected { path.addLine(to: p) } else { path.move(to: p) }
                    connected = true
                }
                if curve.lineStyle == 3 { clipped.fill(path, with: .color(curve.color)) }
                else { clipped.stroke(path, with: .color(curve.color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: curve.lineStyle == 1 ? [7, 5] : curve.lineStyle == 2 ? [1, 4] : [])) }
            }
            if let p = markerPoint(a) {
                var path = Path()
                if marker.lines == 1 || marker.lines == 3 { path.move(to: CGPoint(x: p.x, y: a.minY)); path.addLine(to: CGPoint(x: p.x, y: a.maxY)) }
                if marker.lines == 2 || marker.lines == 3 { path.move(to: CGPoint(x: a.minX, y: p.y)); path.addLine(to: CGPoint(x: a.maxX, y: p.y)) }
                clipped.stroke(path, with: .color(.orange), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                clipped.stroke(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(.orange), lineWidth: 2)
                clipped.draw(Text(marker.title).font(.caption).foregroundColor(.orange), at: CGPoint(x: p.x + 7, y: p.y - 8), anchor: .leading)
            }
        }
    }
    private func axisTitle(_ axis: NeoPlotAxisID) -> String {
        if let title = axes[axis]?.title, !title.isEmpty { return title }
        let index = axis.horizontal ? 0 : 1
        let matching = curves.filter { axis.horizontal ? $0.xAxis == axis : $0.yAxis == axis }
        let units = Set(matching.compactMap { $0.units.count > index ? $0.units[index] : nil })
        let label = axis.horizontal ? "x" : "y"
        return units.count == 1 && units.first != "" ? label + " [" + units.first! + "]" : label
    }
    func svg(size: CGSize) -> String {
        func n(_ value: CGFloat) -> String { String(format: "%.8g", Double(value)) }
        func escape(_ string: String) -> String { string.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;") }
        let a = area(size)
        var svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(n(size.width))\" height=\"\(n(size.height))\" viewBox=\"0 0 \(n(size.width)) \(n(size.height))\"><rect width=\"100%\" height=\"100%\" fill=\"white\"/><defs><clipPath id=\"plot\"><rect x=\"\(n(a.minX))\" y=\"\(n(a.minY))\" width=\"\(n(a.width))\" height=\"\(n(a.height))\"/></clipPath></defs>"
        func text(_ value: String, _ point: CGPoint, anchor: String = "middle", color: String = "#555", rotation: Int = 0) -> String {
            "<text x=\"\(n(point.x))\" y=\"\(n(point.y + 3))\" text-anchor=\"\(anchor)\" fill=\"\(color)\" font-family=\"sans-serif\" font-size=\"11\" transform=\"rotate(\(rotation) \(n(point.x)) \(n(point.y)))\">\(escape(value))</text>"
        }
        for axis in NeoPlotAxisID.allCases {
            guard let scale = scales[axis] else { continue }
            for value in scale.ticks {
                guard let f = scale.fraction(value) else { continue }
                if grid {
                    let href = scales[.bottom] == nil ? NeoPlotAxisID.top : .bottom
                    let vref = scales[.left] == nil ? NeoPlotAxisID.right : .left
                    if axis == href { let pos = a.minX + f * a.width; svg += "<path d=\"M\(n(pos)) \(n(a.minY))V\(n(a.maxY))\" fill=\"none\" stroke=\"#ddd\"/>" }
                    if axis == vref { let pos = a.maxY - f * a.height; svg += "<path d=\"M\(n(a.minX)) \(n(pos))H\(n(a.maxX))\" fill=\"none\" stroke=\"#ddd\"/>" }
                }
                svg += text(number(value), tickPoint(axis, fraction: f, area: a), anchor: axis == .left ? "end" : axis == .right ? "start" : "middle")
            }
            svg += text(axisTitle(axis), titlePoint(axis, area: a), rotation: axis.horizontal ? 0 : axis == .left ? -90 : 90)
        }
        svg += "<rect x=\"\(n(a.minX))\" y=\"\(n(a.minY))\" width=\"\(n(a.width))\" height=\"\(n(a.height))\" fill=\"none\" stroke=\"#aaa\"/>"
        if !title.isEmpty { svg += text(title, CGPoint(x: size.width / 2, y: 14)) }
        if exportLegend {
            for (index, curve) in curves.enumerated() {
                let p = legendPoint(index, size: size), hex = colorHex(curve.color)
                svg += "<circle cx=\"\(n(p.x + 3))\" cy=\"\(n(p.y))\" r=\"3\" fill=\"\(hex)\"/>"
                let name = curve.name.count > 35 ? String(curve.name.prefix(34)) + "…" : curve.name
                svg += text(name, CGPoint(x: p.x + 12, y: p.y), anchor: "start", color: hex)
            }
        }
        for curve in curves {
            let hex = colorHex(curve.color)
            var path = "", connected = false
            for raw in curve.points {
                guard let p = point(raw, xAxis: curve.xAxis, yAxis: curve.yAxis, area: a) else { connected = false; continue }
                if curve.lineStyle == 3 { svg += "<circle cx=\"\(n(p.x))\" cy=\"\(n(p.y))\" r=\"2\" fill=\"\(hex)\" clip-path=\"url(#plot)\"/>" }
                else { path += (connected ? "L" : "M") + n(p.x) + " " + n(p.y) + " "; connected = true }
            }
            let dash = curve.lineStyle == 1 ? "7 5" : curve.lineStyle == 2 ? "1 4" : ""
            svg += "<path d=\"\(path)\" fill=\"none\" stroke=\"\(hex)\" stroke-width=\"\(lineWidth)\" stroke-linecap=\"round\" stroke-dasharray=\"\(dash)\" clip-path=\"url(#plot)\"/>"
        }
        if let p = markerPoint(a) {
            var path = ""
            if marker.lines == 1 || marker.lines == 3 { path += "M\(n(p.x)) \(n(a.minY))V\(n(a.maxY)) " }
            if marker.lines == 2 || marker.lines == 3 { path += "M\(n(a.minX)) \(n(p.y))H\(n(a.maxX))" }
            svg += "<g clip-path=\"url(#plot)\"><path d=\"\(path)\" fill=\"none\" stroke=\"#f80\" stroke-dasharray=\"4 3\"/><circle cx=\"\(n(p.x))\" cy=\"\(n(p.y))\" r=\"4\" fill=\"none\" stroke=\"#f80\"/>"
            svg += text(marker.title, CGPoint(x: p.x + 7, y: p.y - 8), anchor: "start", color: "#f80") + "</g>"
        }
        return svg + "</svg>"
    }
    private func colorHex(_ color: Color) -> String {
        #if os(iOS)
        let native = UIColor(color); var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, alpha: CGFloat = 0
        native.getRed(&r, green: &g, blue: &b, alpha: &alpha)
        #else
        let native = NSColor(color).usingColorSpace(.deviceRGB) ?? .systemBlue
        let r = native.redComponent, g = native.greenComponent, b = native.blueComponent
        #endif
        return String(format: "#%02x%02x%02x", Int(max(0, min(1, r)) * 255), Int(max(0, min(1, g)) * 255), Int(max(0, min(1, b)) * 255))
    }
}

private enum NeoPlotExportError: Error { case failed }
private struct NeoPlotExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf, .png, .svg] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
private struct NeoPlotShareItem: Identifiable { let id = UUID(); let url: URL }
#if os(iOS)
private struct NeoPlotShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#else
private struct NeoPlotShareSheet: View {
    let url: URL
    @Environment(\.dismiss) private var dismiss
    var body: some View { VStack(spacing: 20) { ShareLink(item: url); Button("OK") { dismiss() } }.padding(30) }
}
#endif
